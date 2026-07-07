-- week3_reliability.sql
-- Week 3 Assignment
-- Submit TWO files:
--   1. week3_reliability.sql  (this file — SQL tasks)
--   2. transactional_loader.py (Python task — Q5)
--
-- All SQL runs against the normalized schema from Week 2
-- (drivers, riders, locations, trips)

-- ─────────────────────────────────────────────────────────────────
-- Q1: Add indexes to the trips table
--
-- Before adding ANY index, run EXPLAIN ANALYZE on each query below
-- and record the execution time in a comment.
-- Then add your indexes and run EXPLAIN ANALYZE again.
-- The comparison IS the answer — not just the CREATE INDEX statement.
-- ─────────────────────────────────────────────────────────────────

-- Baseline queries — run EXPLAIN ANALYZE on each BEFORE indexing:

-- Query A: filter by driver
EXPLAIN ANALYZE
SELECT * FROM trips WHERE driver_id = 3;

-- Query B: filter by status
EXPLAIN ANALYZE
SELECT * FROM trips WHERE status = 'cancelled';

-- Query C: filter by driver AND status (common in the pipeline)
EXPLAIN ANALYZE
SELECT * FROM trips
WHERE driver_id = 3 AND status = 'completed';

-- YOUR INDEXES HERE:
-- (add indexes, then re-run the EXPLAIN ANALYZE queries above)

--Query A
CREATE INDEX idx_trips_driver
ON trips(driver_id);

--Query B
CREATE INDEX idx_trips_status
ON trips(status);

--Query C
CREATE INDEX idx_trips_driver_status
ON trips(driver_id, status);


-- Record results in comments, e.g.:
-- Query A before: Seq Scan, execution time = X ms
-- Query A after:  Index Scan using ..., execution time = Y ms


-- Query A Before:
-- Plan: Seq Scan
-- Execution Time: 361.559 ms

-- Query A After:
-- Plan: Bitmap Heap Scan using idx_trips_driver_status
-- Execution Time: 144.461 ms

-- Query B Before:
-- Plan: Seq Scan
-- Execution Time: 110.412 ms

-- Query B After:
-- Plan: Bitmap Heap Scan using idx_trips_status
-- Execution Time: 43.755 ms

-- Query C Before:
-- Plan: Seq Scan
-- Execution Time: 34.987 ms

-- Query C After:
-- Plan: Bitmap Heap Scan using idx_trips_driver_status
-- Execution Time: 24.287 ms


-- ─────────────────────────────────────────────────────────────────
-- Q2: Create completed_trips_view
--
-- Must return only completed trips with ALL of these columns:
--   trip_id, driver_name, rider_name,
--   pickup_city, dropoff_city,
--   fare_amount, distance_km, rating,
--   payment_method, requested_at, completed_at
--
-- No IDs in the output — use JOINs to resolve all foreign keys.
-- ─────────────────────────────────────────────────────────────────

-- YOUR VIEW HERE:


CREATE VIEW completed_trips_view AS
SELECT
    t.trip_id,
    d.name AS driver_name,
    p.name AS rider_name,
    l1.city_name AS pickup_city,
    l2.city_name AS dropoff_city,
    t.fare_amount,
    t.distance_km,
    t.rating,
    pm.name AS payment_method,
    t.requested_at,
    t.completed_at
FROM trips t
JOIN drivers d
    ON t.driver_id = d.driver_id
JOIN passengers p
    ON t.passenger_id = p.passenger_id
JOIN locations l1
    ON t.pickup_location_id = l1.location_id
JOIN locations l2
    ON t.dropoff_location_id = l2.location_id
JOIN payment_methods pm
    ON t.payment_method_id = pm.payment_method_id
WHERE t.status = 'completed';



-- Verify:
-- SELECT * FROM completed_trips_view LIMIT 5;
-- SELECT COUNT(*) FROM completed_trips_view;
-- Expected count: ~2862 (all completed trips)

The count of completed trips is 2862, which matches the expected count.

-- ─────────────────────────────────────────────────────────────────
-- Q3: Create driver_summary view
--
-- Must show one row per driver with:
--   driver_name
--   total_trips          (all statuses)
--   completed_trips
--   cancelled_trips
--   cancellation_rate    (cancelled / total * 100, rounded to 1dp)
--   avg_fare             (completed trips only, rounded to 2dp)
--   avg_rating           (completed trips only, rounded to 1dp)
--
-- Challenge: use COUNT(*) FILTER (WHERE ...) instead of CASE WHEN
-- ─────────────────────────────────────────────────────────────────

-- YOUR VIEW HERE:

CREATE VIEW driver_summary AS
SELECT
    d.name AS driver_name,
    COUNT(*) AS total_trips,
    COUNT(*) FILTER (WHERE t.status = 'completed') AS completed_trips,
    COUNT(*) FILTER (WHERE t.status = 'cancelled') AS cancelled_trips,
    ROUND(
        (
            COUNT(*) FILTER (WHERE t.status = 'cancelled')::NUMERIC
            /
            COUNT(*)
        ) * 100,
        1
    ) AS cancellation_rate,
    ROUND(
        AVG(t.fare_amount) FILTER (WHERE t.status = 'completed'),
        2
    ) AS avg_fare,
    ROUND(
        AVG(t.rating) FILTER (WHERE t.status = 'completed'),
        1
    ) AS avg_rating
FROM drivers d
JOIN trips t
    ON d.driver_id = t.driver_id
GROUP BY d.driver_id, d.name;

-- Verify:
-- SELECT * FROM driver_summary ORDER BY completed_trips DESC;
Verified the driver_summary view, and it returns one row per driver with the expected columns and calculations. 
The results are ordered by completed_trips in descending order.

-- ─────────────────────────────────────────────────────────────────
-- Q4: Transaction with intentional failure
--
-- Write a transaction that:
--   1. Inserts a new driver named 'Test Driver'
--   2. Inserts 3 valid trips for that driver
--   3. Inserts a 4th trip with rating = 99 (violates CHECK constraint)
--
-- The entire transaction should roll back.
-- Verify with: SELECT * FROM drivers WHERE name = 'Test Driver';
-- Expected: 0 rows (atomicity — nothing committed)
-- ─────────────────────────────────────────────────────────────────

-- YOUR TRANSACTION HERE:


BEGIN;

--   1. Inserts a new driver named 'Test Driver'

INSERT INTO drivers (name)
VALUES ('Test Driver');


--   2. Inserts 3 valid trips for that driver

INSERT INTO trips (
    driver_id,
    passenger_id,
    pickup_location_id,
    dropoff_location_id,
    fare_amount,
    distance_km,
    status,
    requested_at,
    completed_at,
    rating,
    payment_method_id
)
VALUES
(6, 1, 1, 2, 350, 8.5, 'completed', NOW(), NOW(), 4.8, 1);

INSERT INTO trips (
    driver_id,
    passenger_id,
    pickup_location_id,
    dropoff_location_id,
    fare_amount,
    distance_km,
    status,
    requested_at,
    completed_at,
    rating,
    payment_method_id
)
VALUES
(7, 1, 1, 2, 450, 8.5, 'completed', NOW(), NOW(), 4.8, 1);

INSERT INTO trips (
    driver_id,
    passenger_id,
    pickup_location_id,
    dropoff_location_id,
    fare_amount,
    distance_km,
    status,
    requested_at,
    completed_at,
    rating,
    payment_method_id
)
VALUES
(8, 1, 1, 2, 550, 8.5, 'completed', NOW(), NOW(), 4.9, 1);


--   3. Inserts a 4th trip with rating = 99 (violates CHECK constraint)
INSERT INTO trips (
    driver_id,
    passenger_id,
    pickup_location_id,
    dropoff_location_id,
    fare_amount,
    distance_km,
    status,
    requested_at,
    completed_at,
    rating,
    payment_method_id
)
VALUES
(7, 1, 1, 2, 450, 8.5, 'completed', NOW(), NOW(), 99, 1);

ROLLBACK;

-- Verification query:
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
-- Expected: 0 / 0

-- The transaction was rolled back successfully, and no rows were inserted for 'Test Driver' 
-- in either the drivers or trips tables.  0/0

-- ─────────────────────────────────────────────────────────────────
-- Q6 (STRETCH): Window function — running total fare per driver
--
-- For each completed trip, show:
--   trip_id, driver_name, requested_at, fare_amount,
--   running_total_fare (driver's cumulative fare up to this trip)
--
-- Use: SUM(fare_amount) OVER (PARTITION BY driver_id ORDER BY requested_at)
-- Order the final output by driver_name, requested_at
-- ─────────────────────────────────────────────────────────────────

-- YOUR QUERY HERE:

SELECT
    t.trip_id,
    d.name AS driver_name,
    t.requested_at,
    t.fare_amount,
    SUM(t.fare_amount) OVER (
        PARTITION BY t.driver_id
        ORDER BY t.requested_at
    ) AS running_total_fare
FROM trips t
JOIN drivers d
    ON t.driver_id = d.driver_id
WHERE t.status = 'completed'
ORDER BY d.name, t.requested_at;
