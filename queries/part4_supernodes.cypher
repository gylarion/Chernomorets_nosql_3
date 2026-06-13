MATCH (u:User)-[r:RATED]->()
WITH u, count(r) AS degree
ORDER BY degree DESC
LIMIT 10
RETURN u.userId AS userId, degree;

MATCH (m:Movie)<-[r:RATED]-()
WITH m, count(r) AS degree
ORDER BY degree DESC
LIMIT 10
RETURN m.title AS title, degree;

MATCH (g:Genre)<-[:HAS_GENRE]-()
WITH g, count(*) AS degree
ORDER BY degree DESC
RETURN g.name AS genre, degree;