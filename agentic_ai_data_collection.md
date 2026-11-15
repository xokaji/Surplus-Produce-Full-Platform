# Master Task: Extract & Compile Real-World Research Datasets for Surplify Paper

## Objective
Act as an autonomous data engineering and research assistant. Your goal is to inspect our local codebase, database (PostgreSQL/PostGIS/MSSQL), configuration files, and external routing/literature sources to generate **8 clean, anonymized, research-ready datasets** inside a new directory: `./paper_dataset/`.

## Execution Rules (CRITICAL)
1. **Parallel Execution:** Where possible, spawn parallel sub-agents or run independent Python/SQL scripts concurrently for Tasks 1 through 8.
2. **Strict Anonymization & Ethics:** Never output personally identifiable information (PII). Hash all `driver_id`, `user_id`, and `order_id` values using SHA-256 (truncated to 12 characters). Do not export real names, phone numbers, license plates, or exact residential addresses.
3. **Read-Only Safety:** Only run `SELECT` queries against databases. Never modify production/staging records.
4. **Fallback Handling:** If a specific table has insufficient live records (e.g., `< 50` rows), extract whatever real records exist first, clearly flag the shortfall in `README_metadata.md`, and generate a clearly labeled `_simulated_calibration` supplement if requested—never mix synthetic rows into real CSVs without explicit tagging (`is_synthetic` column).
5. **Metadata Logging:** At the end of execution, generate `./paper_dataset/README_metadata.md` documenting the exact data source, date range, sample size ($N$), excluded/null rows, and any missing items for every single task.

---

## Task 1: Driver Response Times (Highest Priority)
* **Output File:** `./paper_dataset/1_driver_response_times.csv`
* **Action:**
  1. Inspect the database schema and application/dispatch logs for delivery offer events, push/SMS notifications, and driver acceptance/rejection timestamps.
  2. Extract at least 100–200+ historical or pilot delivery offers.
  3. Compute the exact response latency in seconds (`response_seconds = response_time - sent_time`) for accepted/declined offers, leaving `response_time` and `response_seconds` empty (`null`) for ignored/timed-out offers.
* **Required CSV Columns:**
  `offer_id,driver_id,distance_km,sent_time,response_time,response_seconds,accepted,time_of_day`
  *(Note: `accepted` must be `Y` or `N`; `time_of_day` must be categorized into `Morning`, `Midday`, `Afternoon`, `Evening`, or `Night`.)*

---

## Task 2: Driver Acceptance vs. Pickup Distance
* **Output File:** `./paper_dataset/2_acceptance_vs_distance.csv`
* **Action:**
  1. Using the offer dataset from Task 1 (and any additional historical offer logs), aggregate acceptance rates across pickup distance intervals (`0-1 km`, `1-2 km`, `2-3 km`, `3-4 km`, `4-5 km`, `>5 km`).
  2. Calculate the empirical acceptance probability and 95% binomial confidence interval for each distance bin.
  3. If live offers above 3 km are sparse ($N < 15$ per bin), also generate a ready-to-use bilingual (English/Sinhala) 5-question driver survey markdown file (`./paper_dataset/2b_driver_survey_template.md`) for collecting stated-preference data from 30 local drivers.
* **Required CSV Columns:**
  `distance_bin,bin_midpoint_km,total_offers,accepted_offers,declined_or_ignored_offers,acceptance_rate,ci_95_lower,ci_95_upper`

---

## Task 3: Driver Density Around Pickup Points
* **Output File:** `./paper_dataset/3_driver_density.csv`
* **Action:**
  1. Query PostGIS spatial tables, driver heartbeat/location logs, or active session snapshots for our operational zones (e.g., Colombo suburbs / Ratmalana / Mount Lavinia / Kurunegala / Kandy).
  2. Using `ST_DWithin` (or Haversine distance in Python), count the number of online/available drivers within `1 km`, `2 km`, `3 km`, `4 km`, and `5 km` radii of typical producer/hub pickup coordinates across four time slots (`Morning: 06:00-10:00`, `Midday: 10:00-14:00`, `Afternoon: 14:00-18:00`, `Evening: 18:00-22:00`).
  3. Compute the mean driver count and implied driver density ($\rho$, drivers per $\text{km}^2$, calculated as $\text{count} / (\pi r^2)$).
* **Required CSV Columns:**
  `pickup_zone_id,time_of_day,radius_km,area_sq_km,avg_active_drivers,density_drivers_per_sq_km,snapshot_count`

---

## Task 4: Road Travel Speed and Detour Factor
* **Output File:** `./paper_dataset/4_road_speed_detour.csv`
* **Action:**
  1. Sample 40 realistic pickup-to-dropoff coordinate pairs within our Sri Lankan service area with straight-line (Haversine) distances distributed between `1.0 km` and `5.0 km`.
  2. Query our configured routing engine (OSRM, OpenRouteService, or Google Maps Distance Matrix API—check `.env` / config files for available endpoints/keys) for road distance (`road_distance_km`) and typical travel time (`duration_minutes`) across `Morning`, `Midday`, and `Evening` traffic conditions.
  3. Calculate `detour_factor = road_distance_km / straight_line_km` and `speed_kmh = road_distance_km / (duration_minutes / 60)`.
* **Required CSV Columns:**
  `trip_id,time_of_day,straight_line_km,road_distance_km,duration_minutes,detour_factor,speed_kmh`

---

## Task 5: Real Road Network Extract (OSMnx)
* **Output Files:**
  * `./paper_dataset/5_service_area_network.graphml`
  * `./paper_dataset/5_od_network_distances.csv`
* **Action:**
  1. Check if `osmnx` and `networkx` are installed in the Python environment (install in a temporary venv if needed).
  2. Extract the drivable road network (`network_type='drive'`) covering our primary service area bounding box (or a 6 km radius around our main pickup hub coordinates).
  3. Save the graph as `5_service_area_network.graphml` and compute a shortest-path network distance matrix between anonymized pickup zones and dropoff centroids, comparing `network_distance_km` against `euclidean_distance_km`.
* **Required CSV Columns (`5_od_network_distances.csv`):**
  `origin_zone_id,destination_zone_id,euclidean_distance_km,network_distance_km,network_detour_ratio`

---

## Task 6: Produce Shelf Life & Arrhenius Activation Energy (Literature Search)
* **Output File:** `./paper_dataset/6_produce_shelf_life.csv`
* **Action:**
  1. Search postharvest agricultural literature and repositories for the primary perishable crops handled by Surplify: **Tomato**, **Leafy Greens (Gotukola / Mukunuwenna / Kankun)**, **Banana (Ambul / Kolikuttu)**, and **Brinjal (Eggplant)**.
  2. Extract empirical values at tropical Sri Lankan ambient temperatures (`28 °C` to `32 °C`) for:
     - Total marketable shelf life (in hours) before dropping below acceptable retail grade.
     - Arrhenius activation energy ($E_a$ in $\text{kJ/mol}$) for quality/visual degradation or respiration rate.
     - $Q_{10}$ temperature coefficient.
  3. Inspect our codebase/business rules to document how Surplify defines "usable time" or quality threshold cutoffs.
* **Required CSV Columns:**
  `crop,variety_or_notes,temp_celsius,shelf_life_hours,activation_energy_kj_mol,q10_value,quality_metric_definition,citation_source`

---

## Task 7: Platform Costs, Driver Payouts & Order Payoffs
* **Output File:** `./paper_dataset/7_costs_and_payoffs.csv`
* **Action:**
  1. Inspect our pricing engine, fee configuration files, payment gateway integrations, and order transaction tables.
  2. Extract real or configured economic parameters for a typical micro-lot order in LKR, including:
     - Average micro-lot order value (GMV)
     - Platform commission / service fee per order
     - Base and per-km driver delivery payout
     - Cost per driver offer notification (SMS / FCM push / WhatsApp API cost)
     - Spoilage / unfulfilled order penalty or refund cost
  3. Calculate normalized ratios relative to the average order value (`normalized_to_order_value = parameter_lkr / avg_order_value_lkr`).
* **Required CSV Columns:**
  `parameter_name,value_lkr,normalized_to_order_value,source_file_or_table,notes`

---

## Task 8: Simultaneous Order Arrival & Concurrency Patterns (Optional / High Value)
* **Output File:** `./paper_dataset/8_order_concurrency.csv`
* **Action:**
  1. Query order creation timestamps and driver online session logs to measure simultaneous demand vs. supply.
  2. Aggregate logs into 1-hour time windows (`date`, `hour_of_day`) and count:
     - Number of new orders created (`orders_arrived_count`)
     - Number of distinct drivers online/available during that hour (`active_drivers_online_count`)
     - Mean concurrent active orders (`avg_simultaneous_orders`)
     - Demand-to-supply ratio (`order_to_driver_ratio`)
* **Required CSV Columns:**
  `date,hour_of_day,orders_arrived_count,active_drivers_online_count,avg_simultaneous_orders,order_to_driver_ratio`

---

## Final Verification Checklist
Before finishing, verify that:
- [ ] All generated files exist in `./paper_dataset/`.
- [ ] Every CSV parses cleanly with standard headers and zero PII.
- [ ] `./paper_dataset/README_metadata.md` summarizes sample sizes ($N$), confidence intervals, data collection dates, and any missing data items clearly so they can be reported transparently in the ICARC paper.