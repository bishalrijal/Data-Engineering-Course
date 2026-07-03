--Q1. Add 3 indexes + measure them
--Create indexes on the 3 most-queried columns. 
--Run EXPLAIN ANALYZE before AND after each one. 
--Record the execution times in a comment next to each index — that's the answer, not just the CREATE INDEX.

SELECT
	count(*)
FROM
	trips t;
--1000000

--i. driver_id
-- Without index...
EXPLAIN ANALYZE 
SELECT
	*
FROM
	trips t
WHERE
	driver_id = 2;
--Execution Time: 75.667 ms

--after creating index
CREATE INDEX idx_trips_driver_id ON
trips(driver_id);

EXPLAIN ANALYZE 
SELECT
	*
FROM
	trips t
WHERE
	driver_id = 2;
--Execution Time: 29.427 ms (execution is approximately 2.5 times faster when index is used)

--ii. passenger_id
--without index
EXPLAIN ANALYZE
SELECT
	*
FROM
	trips t
WHERE
	passenger_id = 10;
--Execution Time: 73.386 ms

--with index
CREATE INDEX idx_trips_passenger_id ON trips(passenger_id);

EXPLAIN ANALYZE
SELECT
	*
FROM
	trips t
WHERE
	passenger_id = 10;
--Execution Time: 22.696 ms (Execution time is again approximately 2.5 times faster)


--iii. pickup_location_id
--without index
EXPLAIN ANALYZE  
SELECT
	*
FROM
	trips t
WHERE
	t.pickup_location_id = 3;
--Execution Time: 91.326 ms
--with index
CREATE INDEX idx_trips_pickup_location_id ON
trips(pickup_location_id);

EXPLAIN ANALYZE
SELECT * FROM trips t WHERE pickup_location_id = 3;
--Execution Time: 31.331 ms (3 times faster with index)

-- now lets look at an example where index doesnt do much difference
SELECT
	status,
	count(*)
FROM
	trips t
GROUP BY
	status; --it only has values; cancelled, completed, no_show, i.e. it has a low cardinality
-- without index
EXPLAIN ANALYZE
SELECT
	*
FROM
	trips t
WHERE
	status = 'completed';
--Execution Time: 122.072 ms

--with index
CREATE INDEX idx_trips_status ON
trips(status);

EXPLAIN ANALYZE
SELECT
	*
FROM
	trips t
WHERE
	status = 'completed';
--Execution Time: 146.174 ms (even more slower)
--this shows that index is not suitable when theres a low cardinality..

--Q2. completed_trips_view
-- Join trips + drivers + riders + two locations. Return only completed trips. No IDs visible — use JOINs to show names everywhere.
CREATE VIEW completed_trips_view AS 
SELECT
	d.name driver_name,
	p.name passenger_name,
	pck.city_name pickup_city,
	drp.city_name dropoff_city,
	t.requested_at
FROM
	trips t
INNER JOIN drivers d ON
	t.driver_id = d.driver_id
INNER JOIN passengers p ON
	t.passenger_id = p.passenger_id
INNER JOIN locations pck ON
	t.pickup_location_id = pck.location_id
INNER JOIN locations drp ON
	t.dropoff_location_id = drp.location_id
WHERE t.status='completed';

SELECT * FROM completed_trips_view;


--Q3. driver_summary view
--One row per driver: total trips, completed, cancelled, cancellation rate %, avg fare, avg rating. 
--Use COUNT(*) FILTER 
CREATE VIEW drivers_summary_filter AS
SELECT
	d.name drivers_name,
	count(trip_id) total_trips,
	count(trip_id) FILTER(WHERE status = 'completed') completed_trips,--OR. count(case when status='completed' then 1 else null end)
	count(trip_id) FILTER(WHERE status = 'cancelled') cancelled_trips,
	round(count(trip_id) FILTER(WHERE status = 'cancelled')* 100.00 / NULLIF(count(trip_id), 0), 2) AS cancellation_rate
FROM
	drivers d
LEFT JOIN trips t ON
	t.driver_id = d.driver_id
GROUP BY
	d.name;
--*100.00 is done beforehand to convert bigint to numeric type before the division part 
--So the division after it is "numeric / bigint", which does proper decimal division.
--if *100.00 was done after division,eg:- 4 / 20 as integer division → 0 (truncated, since 0.2 rounds down to 0 in integer math)
--0 * 100.00 -> 0.00 You'd get 0% instead of the correct 20% 
SELECT * FROM drivers_summary_filter;

--Q4. Transaction that fails on purpose
--Insert 1 driver + 3 valid trips + 1 trip with rating=99. Verify 0 rows in both tables after — atomicity confirmed.
-- Include the verification query.
SELECT count(*) FROM drivers; --11
SELECT count(*) FROM trips; -- 1000000
DELETE FROM drivers WHERE name ='Test Driver';
BEGIN;
--i. new driver

INSERT
	INTO
	drivers(name)
VALUES ('Test Driver');
--ii. inserting three valid trips for that driver
SELECT
	*
FROM
	trips
ORDER BY
	trip_id DESC
LIMIT 1;		--done for exporting data
--INSERTING
INSERT
	INTO
	trips (driver_id,
	passenger_id,
	pickup_location_id,
	dropoff_location_id,
	fare_amount,
	distance_km,
	status,
	requested_at,
	completed_at,
	rating,
	payment_method_id)
VALUES
	 ((
SELECT
	driver_id
FROM
	drivers
WHERE
	name = 'Test Driver') ,
13,
4,
3,
162.55,
8.50,
'completed',
NOW(),
NOW(),
4.1,
2);

INSERT
	INTO
	trips (driver_id,
	passenger_id,
	pickup_location_id,
	dropoff_location_id,
	fare_amount,
	distance_km,
	status,
	requested_at,
	completed_at,
	rating,
	payment_method_id)
VALUES
	 ((
SELECT
	driver_id
FROM
	drivers
WHERE
	name = 'Test Driver') ,
13,
4,
3,
212.5,
8.50,
'completed',
NOW(),
NOW(),
3.0,
3);

INSERT
	INTO
	trips (driver_id,
	passenger_id,
	pickup_location_id,
	dropoff_location_id,
	fare_amount,
	distance_km,
	status,
	requested_at,
	completed_at,
	rating,
	payment_method_id)
VALUES
	 ((
SELECT
	driver_id
FROM
	drivers
WHERE
	name = 'Test Driver') ,
13,
4,
3,
62.55,
8.50,
'completed',
NOW(),
NOW(),
2.4,
2);

--Invalid trip with rating=99
INSERT
	INTO
	trips (driver_id,
	passenger_id,
	pickup_location_id,
	dropoff_location_id,
	fare_amount,
	distance_km,
	status,
	requested_at,
	completed_at,
	rating,
	payment_method_id)
VALUES
	 ((
SELECT
	driver_id
FROM
	drivers
WHERE
	name = 'Test Driver') ,
13,
4,
3,
2162.55,
8.50,
'completed',
NOW(),
NOW(),
99,
1);
COMMIT;
-- SQL Error [22003]: ERROR: numeric field overflow
-- Detail: A field with precision 2, scale 1 must round to an absolute value less than 10^1.


SELECT count(*) FROM trips; --SQL Error [25P02]: ERROR: current transaction is aborted, commands ignored until end of transaction block

ROLLBACK;

SELECT
	count(*)
FROM
	trips; --1000000 (as expected)
	
SELECT
	COUNT(*)
FROM
	drivers;  --11 (as expected)

SELECT
	COUNT(*)
FROM
	drivers
WHERE
	name = 'Test Driver';--0 (as expected)


SELECT
	COUNT(*)
FROM
	trips t
JOIN drivers d ON
	t.driver_id = d.driver_id
WHERE
	d.name = 'Test Driver'; --0 as expected
	
SELECT
    'drivers' AS tbl,
    COUNT(*) AS test_driver_rows
FROM drivers
WHERE name = 'Test Driver'
UNION ALL
SELECT 'trips', COUNT(*)
FROM trips t
JOIN drivers d ON t.driver_id = d.driver_id
WHERE d.name = 'Test Driver';  --0/0

--STRETCH (Q6)  Running total with SUM() OVER
--For each completed trip, show the driver's running total fare using SUM() OVER 
--(PARTITION BY driver_id ORDER BY requested_at). Not required — but worth trying.
SELECT
	driver_id,
	trip_id,
	requested_at,
	fare_amount,
	SUM(fare_amount) OVER (
        PARTITION BY driver_id
ORDER BY
	requested_at
    ) AS running_total
FROM
	trips
WHERE
	status = 'completed'
ORDER BY
	driver_id,
	requested_at;
SELECT
    'drivers' AS tbl,
    COUNT(*) AS test_driver_rows
FROM drivers
WHERE name = 'Test Driver'
UNION ALL
SELECT 'trips', COUNT(*)
FROM trips t
JOIN drivers d ON t.driver_id = d.driver_id
WHERE d.name = 'Test Driver';