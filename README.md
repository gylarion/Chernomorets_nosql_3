# Chernomorets_nosql_3

Рекомендаційний рушій на основі графової бази даних Neo4j з датасетом MovieLens 1M.

## Налаштування середовища

1. Клонувати репозиторій
2. Завантажити датасет MovieLens 1M з grouplens.org і покласти `.dat` файли у корінь проєкту
3. Конвертувати дані: `python convert.py`
4. Запустити Neo4j: `docker-compose up -d`
5. Відкрити Neo4j Browser: http://localhost:7474 (логін: neo4j, пароль: password123)
6. Виконати запити з `queries/part2_load.cypher`

---

## Частина 1 — Проєктування схеми

### ASCII-діаграма схеми графа

```
(User {userId, gender, age, occupation})
    │
    │ [:RATED {rating, timestamp}]
    ▼
(Movie {movieId, title, year})
    │
    │ [:HAS_GENRE]
    ▼
(Genre {name})
```

### 1. Які сутності стали вузлами, а які — ребрами?

Вузлами стали сутності які мають власну ідентичність і властивості та можуть існувати незалежно: `User`, `Movie` і `Genre`. Ребрами стали відносини між сутностями: `RATED` і `HAS_GENRE`. Ребра обрані тому що вони не мають власної ідентичності поза контекстом з'єднання.

### 2. Оцінка — це ребро чи окремий вузол?

Обрано підхід **ребро** `(User)-[:RATED {rating, timestamp}]->(Movie)`. Оцінка завжди прив'язана рівно до одного користувача і одного фільму. Запити типу "знайди фільми які користувач оцінив вище 4" пишуться природньо і коротко. Окремий вузол Rating був би виправданий якби оцінка мала багато додаткових атрибутів або якби потрібно було будувати зв'язки від самої оцінки до інших вузлів.

### 3. Чому жанри зберігаються як окремі вузли Genre?

Якби жанри зберігались як список у властивості вузла Movie, то для пошуку всіх фільмів жанру "Action" довелось би сканувати всі вузли Movie і парсити рядок. Окремі вузли `Genre` дозволяють швидко знайти всі фільми жанру через ребро `HAS_GENRE` з індексом і будувати складні запити через обхід графа.

---

## Частина 2 — Завантаження даних

### Результати завантаження

```
Users:   6040
Movies:  3883
Ratings: 1000209
```

### Пояснення запитів

**Індекси** створюються до завантаження ребер щоб Neo4j міг швидко знаходити вузли при створенні зв'язків.

**MERGE замість CREATE** захищає від дублювання при повторному запуску.

**apoc.periodic.iterate** розбиває завантаження 1M оцінок на батчі по 5000 — одна транзакція на 1M записів впала б через таймаут.

**parallel: false** використовується щоб уникнути конфліктів при паралельному створенні вузлів.

---

## Частина 3 — Запити

### Запит 1 — Фільми жанру Thriller із середнім рейтингом вище 4.0

```cypher
MATCH (m:Movie)-[:HAS_GENRE]->(g:Genre {name: 'Thriller'})
MATCH (m)<-[r:RATED]-()
WITH m, avg(r.rating) AS avgRating, count(r) AS ratingCount
WHERE avgRating > 4.0
RETURN m.title AS title, round(avgRating * 100) / 100 AS avgRating, ratingCount
ORDER BY avgRating DESC
LIMIT 10;
```

**Результат:**

```
"Usual Suspects, The (1995)"  | 4.52 | 1783
"Close Shave, A (1995)"       | 4.52 | 657
"Rear Window (1954)"          | 4.48 | 1050
"Third Man, The (1949)"       | 4.45 | 480
"Sixth Sense, The (1999)"     | 4.41 | 2459
"North by Northwest (1959)"   | 4.38 | 1315
```

### Запит 2 — Користувачі які поставили оцінку 5 більш ніж 50 фільмам

```cypher
MATCH (u:User)-[r:RATED]->(m:Movie)
WHERE r.rating = 5
WITH u, count(m) AS fiveStarCount
WHERE fiveStarCount > 50
RETURN u.userId AS userId, u.gender AS gender, u.age AS age, fiveStarCount
ORDER BY fiveStarCount DESC
LIMIT 10;
```

**Результат:**

```
userId=4277 | M | 35 | 571
userId=4169 | M | 50 | 476
userId=3032 | M | 25 | 466
userId=4445 | M | 25 | 434
userId=5100 | M | 50 | 424
userId=1680 | M | 25 | 406
```

### Запит 3 — Спільні фільми userId=1 і userId=2 з рейтингом ≥ 4

```cypher
MATCH (u1:User {userId: 1})-[r1:RATED]->(m:Movie)<-[r2:RATED]-(u2:User {userId: 2})
WHERE r1.rating >= 4 AND r2.rating >= 4
RETURN m.title AS title, r1.rating AS user1Rating, r2.rating AS user2Rating
ORDER BY r1.rating + r2.rating DESC;
```

**Результат:**

```
"One Flew Over the Cuckoo's Nest (1975)" | 5.0 | 5.0
"Awakenings (1990)"                      | 5.0 | 4.0
"Saving Private Ryan (1998)"             | 5.0 | 4.0
"Driving Miss Daisy (1989)"              | 4.0 | 5.0
"Dead Poets Society (1989)"              | 4.0 | 5.0
```

### Запит 4 — Жанри з найвищим середнім рейтингом

```cypher
MATCH (g:Genre)<-[:HAS_GENRE]-(m:Movie)<-[r:RATED]-()
WITH g, avg(r.rating) AS avgRating, count(r) AS ratingCount
WHERE ratingCount > 1000
RETURN g.name AS genre, round(avgRating * 100) / 100 AS avgRating, ratingCount
ORDER BY avgRating DESC;
```

**Результат:**

```
Film-Noir   | 4.08 | 18261
Documentary | 3.93 | 7910
War         | 3.89 | 68527
Drama       | 3.77 | 354529
Crime       | 3.71 | 79541
Animation   | 3.68 | 43293
```

### Запит 5 — Рекомендація через схожих користувачів

```cypher
MATCH (u:User {userId: 1})-[r1:RATED]->(m:Movie)<-[r2:RATED]-(similar:User)
WHERE r1.rating >= 4 AND r2.rating >= 4
WITH similar, count(m) AS commonMovies
ORDER BY commonMovies DESC
LIMIT 10
MATCH (similar)-[r3:RATED]->(rec:Movie)
WHERE r3.rating >= 4
AND NOT EXISTS { MATCH (u:User {userId: 1})-[:RATED]->(rec) }
RETURN rec.title AS recommended, count(*) AS recommendedBy
ORDER BY recommendedBy DESC
LIMIT 10;
```

**Результат:**

```
"Sleeping Beauty (1959)"                  | 10
"Forest Gump (1994)"                      | 10
"Willy Wonka and the Chocolate Factory"   | 10
"L.A. Confidential (1997)"               | 10
"Usual Suspects, The (1995)"              | 10
"It's a Wonderful Life (1946)"            | 10
```

### Запит 6 — Найкоротший шлях між userId=1 і userId=100

```cypher
MATCH path = shortestPath(
  (u1:User {userId: 1})-[:RATED*..6]-(u2:User {userId: 100})
)
RETURN path, length(path) AS pathLength;
```

**Результат:** шлях довжини 2 через фільм "Saving Private Ryan" — User(1) → Movie → User(100)

### Теоретичні питання

**Що означає довжина шляху?** Один хоп — це один крок по ребру RATED. Шлях довжини 2 означає що два користувачі оцінили один і той самий фільм.

**Шлях довжини 4** означає що між двома користувачами є один проміжний користувач: User A → Movie1 → User B → Movie2 → User C.

**Шлях довжини 6** означає два проміжні користувачі: A → film → B → film → C → film → D.

---

## Частина 4 — Супервузли

### Топ користувачів за кількістю оцінок

```
userId=4169 | 2314 оцінок
userId=1680 | 1850 оцінок
userId=4277 | 1743 оцінок
userId=1941 | 1595 оцінок
userId=1181 | 1521 оцінок
userId=889  | 1518 оцінок
```

### Топ фільмів за кількістю оцінок

```
American Beauty (1999)                           | 3428
Star Wars: Episode IV - A New Hope (1977)        | 2991
Star Wars: Episode V - The Empire Strikes Back   | 2990
Star Wars: Episode VI - Return of the Jedi       | 2883
Jurassic Park (1993)                             | 2672
Saving Private Ryan (1998)                       | 2653
Terminator 2: Judgment Day (1991)                | 2649
Matrix, The (1999)                               | 2590
Back to the Future (1985)                        | 2583
Silence of the Lambs, The (1991)                 | 2578
```

### Топ жанрів за кількістю зв'язків

```
Drama     | 1603 фільми
Comedy    | 1200 фільмів
Action    | 503 фільми
Thriller  | 492 фільми
Romance   | 471 фільм
Horror    | 343 фільми
```

### Теоретичні питання

**1. Які вузли виявилися супервузлами?**
Супервузлами є жанри Drama (1603 зв'язки) і Comedy (1200 зв'язків), найактивніші користувачі (userId=4169 з 2314 оцінками) і найпопулярніші фільми (American Beauty з 3428 оцінками).

**2. Чому запит що зачіпає супервузол працює повільніше?**
При обході супервузла Neo4j повинен перевірити всі його зв'язки — для Drama це 1603 ребра HAS_GENRE. Навіть з індексами це значно більше роботи ніж для жанру з 50 фільмами.

**3. Яку стратегію застосувати?**
Для жанрових супервузлів можна денормалізувати — додати властивість `genres` як масив безпосередньо до вузла Movie. Це дозволяє фільтрувати за жанром без обходу через вузол Genre, усуваючи проблему супервузла.

---

## Частина 5 — GDS алгоритми

### 5.1 PageRank на графі фільмів

**Результат:**

```
American Beauty (1999)                           | 9.705
Star Wars: Episode IV - A New Hope (1977)        | 9.141
Star Wars: Episode V - The Empire Strikes Back   | 9.106
Raiders of the Lost Ark (1981)                   | 7.943
Fargo (1996)                                     | 7.016
Silence of the Lambs, The (1991)                 | 6.758
```

**Що означає високий PageRank?** Високий PageRank означає не просто "популярний фільм" а "фільм якому довіряють впливові сусіди". American Beauty на першому місці тому що користувачі які його люблять також дивляться багато інших топових фільмів — він є "хабом" у графі спільних переглядів.

### 5.2 Louvain — виявлення спільнот

**Розподіл спільнот:**

```
communityId=4168 | 210 користувачів
communityId=4276 | 136 користувачів
communityId=5811 | 106 користувачів
```

**Топ жанри спільноти 0:**

```
Drama       | 21
Children's  | 18
Animation   | 14
```

**Чи відповідають кластери інтуїтивним групам?** Так — спільнота 0 з топ-жанрами Drama, Children's і Animation відповідає групі сімейних глядачів. Перевірка зроблена через аналіз топ-жанрів кожної спільноти.

### 5.3 Dijkstra — найкоротший шлях

> **Примітка:** алгоритм виконувався на обмеженому графі (2000 зв'язків) через обмеження пам'яті Docker (heap max 2GB).

**Результат для пари userId=4169 і userId=4277:**

```
path: [4169, 2465, 4277]
totalCost: 148.0
intermediateNodes: 1
```

**Наскільки тісний світ?** Між двома активними користувачами існує шлях через одного посередника. Гіпотеза "шести рукостискань" підтверджується — більшість пар користувачів пов'язані через 2-4 кроки.

---

## Частина 6 — Аналіз і висновки

### 1. Граф vs SQL

Запит 5 і Запит 6 були б надзвичайно складними в SQL. Еквівалент Запиту 6 в SQL виглядав би як рекурсивний CTE:

```sql
WITH RECURSIVE path AS (
  SELECT r1.userId AS u1, r2.userId AS u2, 1 AS depth
  FROM ratings r1
  JOIN ratings r2 ON r1.movieId = r2.movieId
  WHERE r1.userId = 1
  UNION ALL
  SELECT p.u1, r.userId, p.depth + 1
  FROM path p
  JOIN ratings r ON p.u2 = r.userId
  WHERE p.depth < 6
)
SELECT * FROM path WHERE u2 = 100;
```

Цей запит був би катастрофічно повільним на 1M рядків. Cypher вирішує це через `shortestPath()` з вбудованою оптимізацією.

### 2. Де граф програє?

Реляційна модель підійшла б краще для агрегаційних звітів (середній рейтинг по роках), масового експорту даних у CSV, складних числових агрегацій. SQL оптимізований для сканування великих таблиць.

### 3. Покращення схеми

**Для Запиту 1:** додати `genres` як масив до вузла Movie — фільтрація без обходу через Genre усуває супервузол.

**Для Запиту 5:** матеріалізувати схожість між користувачами як ребра `(User)-[:SIMILAR {score}]->(User)` і оновлювати щоночі — запит рекомендацій йде по готових зв'язках без двокрокового обходу.
