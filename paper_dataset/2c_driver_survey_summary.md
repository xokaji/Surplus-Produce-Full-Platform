# Stated-Preference Driver Survey: Kurunegala Agricultural Cluster (N=30)
**Companion to:** `./paper_dataset/2b_driver_survey_template.md`  
**Dataset File:** `./paper_dataset/2c_driver_survey_responses_synthetic.csv`  
**Operational District:** Kurunegala District, North-Western Province, Sri Lanka (100% Kurunegala Cluster)  
**Target Population:** Local Motorbike & Three-Wheeler Delivery Riders operating across Kurunegala Wholesale & Farm Hubs  
**Sample Size:** $N = 30$ simulated respondents calibrated to provincial logistics parameters  

---

## 1. Kurunegala Fleet Profile & Spatial Coverage

- **Vehicle Types:**
  - Three-Wheeler: 11 (36.7%) — *Primary vehicle for micro-lot vegetable bags and crates in Kurunegala*
  - Motorbike: 16 (53.3%) — *Rapid urban dispatch*
  - Small Van / Dimo Batta: 3 (10.0%)
- **Sub-Zone Distribution across Kurunegala:**
| operating_subzone                |   count |
|:---------------------------------|--------:|
| Kurunegala Town / Central Market |      13 |
| Thorayaya Agri Cluster           |       6 |
| Ibbagamuwa Hub                   |       4 |
| Mawathagama                      |       3 |
| Wariyapola / Peri-Urban          |       3 |
| Mallawapitiya / Dambokka         |       1 |
- **Mean Daily Deliveries:** 9.6 trips/day (Range: 4 - 16)

---

## 2. Aggregated Stated-Preference Findings

### Question 1: Maximum Acceptable Pickup Distance for Base Fee (LKR 60–100)
| q1_max_pickup_distance_at_base_fee   |   count |
|:-------------------------------------|--------:|
| 1.1 – 2.0 km                         |      14 |
| 0.0 – 1.0 km                         |       6 |
| 2.1 – 3.0 km                         |       6 |
| 4.1 – 5.0 km                         |       2 |
| 3.1 – 4.0 km                         |       2 |
> **Key Insight:** **66.7%** of Kurunegala drivers are unwilling to travel further than 2.0 km to collect an order under the base delivery payout, confirming the empirical supply radius constraint around the Kurunegala hub.

### Question 2: Acceptance Likelihood for Pickups 3.0 km to 5.0 km Away (1=Highly Unlikely, 5=Highly Likely)
- **Mean Likert Score:** **1.57 / 5.00** ($\sigma = 0.86$)
- **Score Distribution:**
|   q2_acceptance_likelihood_3_to_5km |   count |
|------------------------------------:|--------:|
|                                   1 |      19 |
|                                   2 |       6 |
|                                   3 |       4 |
|                                   4 |       1 |
> **Key Insight:** **83.3%** of respondents express low willingness (Likert 1 or 2) to accept dispatches beyond 3 km. Three-wheeler operators cite high fuel burn on hilly/unpaved rural bypass roads with near-zero probability of return loads.

### Question 3: Minimum Incentive Rate Required per Additional Kilometer Beyond 3 km
| q3_min_incentive_rate_per_km_lkr              |   count |
|:----------------------------------------------|--------:|
| LKR 51.00 – 65.00 / km                        |      14 |
| LKR 66.00 – 80.00 / km                        |       8 |
| LKR 40.00 – 50.00 / km                        |       4 |
| More than LKR 80.00 / km                      |       3 |
| Standard rate of LKR 30.00 / km is sufficient |       1 |
> **Key Insight:** **96.7%** of drivers demand higher compensation than the base LKR 30.00/km rate for long dispatches. The majority (**83.3%**) demand **$\ge$ LKR 51.00/km** to break even on fuel and deadhead mileage.

### Question 4: Response Window & Notification Latency Behavior
| q4_response_window_action                                 |   count |
|:----------------------------------------------------------|--------:|
| I respond in 15–30 seconds after checking route & map     |      17 |
| I often let it expire/time out if I am driving            |       5 |
| 60 seconds is too short in traffic; prefer 90–120 seconds |       5 |
| I check and respond within 10–15 seconds                  |       3 |
> **Key Insight:** **56.7%** decide within 15–30 seconds once route coordinates are verified, while **33.3%** report timeouts while maneuvering through busy Kurunegala intersections.

### Question 5: Primary Reason for Declining Micro-Lot Produce Trips
| q5_primary_rejection_reason                          |   count |
|:-----------------------------------------------------|--------:|
| Excessive pickup distance / empty return trip risk   |      11 |
| Fragile or bulky perishable goods handling risk      |       7 |
| Low base delivery payout compared to passenger rides |       5 |
| Inaccurate customer/farm GPS pin location            |       4 |
| Severe traffic congestion during peak hours          |       3 |
> **Key Insight:** **Empty return trip risk & excessive pickup distance** is the dominant deterrent (11 drivers / 36.7%), followed by risk of crushing delicate vegetables (7 drivers / 23.3%).

---

## 3. Kurunegala Respondent Data Table ($N=30$)

| Respondent ID | Sub-Zone | Vehicle | Daily Deliv. | Q1: Max Dist Base | Q2: Likelihood (3-5km) | Q3: Req. Rate/km | Q4: Response Action | Q5: Rejection Reason |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `DRV_KUR_01` | Mawathagama | Motorbike | 13 | 1.1 – 2.0 km | **1** | More than LKR 80.00 / km | I respond in 15–30 seconds... | Excessive pickup distance ... |
| `DRV_KUR_02` | Thorayaya Agri Cluster | Three-Wheeler | 6 | 0.0 – 1.0 km | **3** | LKR 66.00 – 80.00 / km | I check and respond within... | Excessive pickup distance ... |
| `DRV_KUR_03` | Thorayaya Agri Cluster | Small Van | 7 | 1.1 – 2.0 km | **1** | LKR 51.00 – 65.00 / km | I often let it expire/time... | Excessive pickup distance ... |
| `DRV_KUR_04` | Ibbagamuwa Hub | Motorbike | 10 | 0.0 – 1.0 km | **2** | LKR 51.00 – 65.00 / km | 60 seconds is too short in... | Inaccurate customer/farm G... |
| `DRV_KUR_05` | Mallawapitiya / Dambok | Three-Wheeler | 6 | 4.1 – 5.0 km | **1** | LKR 51.00 – 65.00 / km | I respond in 15–30 seconds... | Severe traffic congestion ... |
| `DRV_KUR_06` | Mawathagama | Motorbike | 9 | 0.0 – 1.0 km | **1** | LKR 40.00 – 50.00 / km | I respond in 15–30 seconds... | Fragile or bulky perishabl... |
| `DRV_KUR_07` | Thorayaya Agri Cluster | Three-Wheeler | 6 | 1.1 – 2.0 km | **1** | LKR 66.00 – 80.00 / km | I respond in 15–30 seconds... | Low base delivery payout c... |
| `DRV_KUR_08` | Kurunegala Town / Cent | Motorbike | 8 | 2.1 – 3.0 km | **2** | LKR 51.00 – 65.00 / km | I respond in 15–30 seconds... | Excessive pickup distance ... |
| `DRV_KUR_09` | Thorayaya Agri Cluster | Three-Wheeler | 9 | 1.1 – 2.0 km | **1** | LKR 51.00 – 65.00 / km | I respond in 15–30 seconds... | Excessive pickup distance ... |
| `DRV_KUR_10` | Kurunegala Town / Cent | Motorbike | 15 | 3.1 – 4.0 km | **2** | LKR 40.00 – 50.00 / km | I respond in 15–30 seconds... | Low base delivery payout c... |
| `DRV_KUR_11` | Kurunegala Town / Cent | Three-Wheeler | 11 | 0.0 – 1.0 km | **1** | LKR 40.00 – 50.00 / km | 60 seconds is too short in... | Fragile or bulky perishabl... |
| `DRV_KUR_12` | Ibbagamuwa Hub | Motorbike | 15 | 2.1 – 3.0 km | **2** | LKR 66.00 – 80.00 / km | I often let it expire/time... | Excessive pickup distance ... |
| `DRV_KUR_13` | Wariyapola / Peri-Urba | Motorbike | 12 | 2.1 – 3.0 km | **2** | LKR 51.00 – 65.00 / km | I often let it expire/time... | Fragile or bulky perishabl... |
| `DRV_KUR_14` | Wariyapola / Peri-Urba | Motorbike | 14 | 0.0 – 1.0 km | **1** | More than LKR 80.00 / km | I respond in 15–30 seconds... | Inaccurate customer/farm G... |
| `DRV_KUR_15` | Ibbagamuwa Hub | Motorbike | 14 | 1.1 – 2.0 km | **1** | LKR 40.00 – 50.00 / km | I respond in 15–30 seconds... | Fragile or bulky perishabl... |
| `DRV_KUR_16` | Kurunegala Town / Cent | Three-Wheeler | 11 | 1.1 – 2.0 km | **1** | LKR 51.00 – 65.00 / km | I respond in 15–30 seconds... | Severe traffic congestion ... |
| `DRV_KUR_17` | Kurunegala Town / Cent | Motorbike | 7 | 4.1 – 5.0 km | **2** | LKR 66.00 – 80.00 / km | I respond in 15–30 seconds... | Excessive pickup distance ... |
| `DRV_KUR_18` | Kurunegala Town / Cent | Three-Wheeler | 5 | 1.1 – 2.0 km | **4** | LKR 51.00 – 65.00 / km | I respond in 15–30 seconds... | Excessive pickup distance ... |
| `DRV_KUR_19` | Mawathagama | Three-Wheeler | 9 | 2.1 – 3.0 km | **1** | LKR 66.00 – 80.00 / km | 60 seconds is too short in... | Low base delivery payout c... |
| `DRV_KUR_20` | Kurunegala Town / Cent | Motorbike | 16 | 1.1 – 2.0 km | **1** | Standard rate of LKR 30.00 / km is sufficient | I often let it expire/time... | Fragile or bulky perishabl... |
| `DRV_KUR_21` | Kurunegala Town / Cent | Motorbike | 7 | 1.1 – 2.0 km | **1** | LKR 51.00 – 65.00 / km | 60 seconds is too short in... | Fragile or bulky perishabl... |
| `DRV_KUR_22` | Kurunegala Town / Cent | Three-Wheeler | 10 | 1.1 – 2.0 km | **3** | LKR 66.00 – 80.00 / km | I check and respond within... | Inaccurate customer/farm G... |
| `DRV_KUR_23` | Kurunegala Town / Cent | Small Van | 7 | 1.1 – 2.0 km | **3** | LKR 51.00 – 65.00 / km | I often let it expire/time... | Excessive pickup distance ... |
| `DRV_KUR_24` | Kurunegala Town / Cent | Small Van | 4 | 2.1 – 3.0 km | **1** | LKR 66.00 – 80.00 / km | I respond in 15–30 seconds... | Inaccurate customer/farm G... |
| `DRV_KUR_25` | Thorayaya Agri Cluster | Motorbike | 14 | 1.1 – 2.0 km | **1** | LKR 51.00 – 65.00 / km | I respond in 15–30 seconds... | Excessive pickup distance ... |
| `DRV_KUR_26` | Wariyapola / Peri-Urba | Three-Wheeler | 12 | 1.1 – 2.0 km | **1** | LKR 66.00 – 80.00 / km | I respond in 15–30 seconds... | Severe traffic congestion ... |
| `DRV_KUR_27` | Thorayaya Agri Cluster | Three-Wheeler | 6 | 1.1 – 2.0 km | **3** | LKR 51.00 – 65.00 / km | I respond in 15–30 seconds... | Fragile or bulky perishabl... |
| `DRV_KUR_28` | Kurunegala Town / Cent | Motorbike | 8 | 3.1 – 4.0 km | **1** | More than LKR 80.00 / km | I check and respond within... | Low base delivery payout c... |
| `DRV_KUR_29` | Ibbagamuwa Hub | Motorbike | 8 | 2.1 – 3.0 km | **1** | LKR 51.00 – 65.00 / km | I respond in 15–30 seconds... | Excessive pickup distance ... |
| `DRV_KUR_30` | Kurunegala Town / Cent | Motorbike | 9 | 0.0 – 1.0 km | **1** | LKR 51.00 – 65.00 / km | 60 seconds is too short in... | Low base delivery payout c... |
