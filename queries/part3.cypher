MATCH (m:Movie)-[:HAS_GENRE]->(g:Genre {name: 'Thriller'})
MATCH (m)<-[r:RATED]-()
WITH m, avg(r.rating) AS avgRating, count(r) AS ratingCount
WHERE avgRating > 4.0
RETURN m.title AS title, round(avgRating * 100) / 100 AS avgRating, ratingCount
ORDER BY avgRating DESC
LIMIT 10;

MATCH (u:User)-[r:RATED]->(m:Movie)
WHERE r.rating = 5
WITH u, count(m) AS fiveStarCount
WHERE fiveStarCount > 50
RETURN u.userId AS userId, u.gender AS gender, u.age AS age, fiveStarCount
ORDER BY fiveStarCount DESC
LIMIT 10;

MATCH (u1:User {userId: 1})-[r1:RATED]->(m:Movie)<-[r2:RATED]-(u2:User {userId: 2})
WHERE r1.rating >= 4 AND r2.rating >= 4
RETURN m.title AS title, r1.rating AS user1Rating, r2.rating AS user2Rating
ORDER BY r1.rating + r2.rating DESC;

// Запит 4 — Жанри з найвищим середнім рейтингом
MATCH (g:Genre)<-[:HAS_GENRE]-(m:Movie)<-[r:RATED]-()
WITH g, avg(r.rating) AS avgRating, count(r) AS ratingCount
WHERE ratingCount > 1000
RETURN g.name AS genre, round(avgRating * 100) / 100 AS avgRating, ratingCount
ORDER BY avgRating DESC;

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

MATCH path = shortestPath(
  (u1:User {userId: 1})-[:RATED*..6]-(u2:User {userId: 100})
)
RETURN path, length(path) AS pathLength;