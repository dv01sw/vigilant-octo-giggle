# Data Schemas Documentation

## 1. Native Case Fields

These fields correspond directly to columns in the `cases` schema.

| Column Name                        | Type           | Allowed Values / Constraints                                                                                                                                                                                                                                                    | Description                                                                                                                             |
| :--------------------------------- | :------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | :-------------------------------------------------------------------------------------------------------------------------------------- |
| **id**                             | _String_       | Unique Identifier (UUID)                                                                                                                                                                                                                                                        | The primary key of the case record.                                                                                                     |
| **name**                           | _string_       | Free text                                                                                                                                                                                                                                                                       | The user readable case ID, must conform to strict patterns like DC0001-2024.                                                            |
| **subtitle**                       | _string_       | Free text                                                                                                                                                                                                                                                                       | Historical, not used anymore.                                                                                                           |
| **notes**                          | _string_       | Free text                                                                                                                                                                                                                                                                       | The narrative of the case.                                                                                                              |
| **status**                         | _enum_         | `open`, `ready_for_documentation`, `closed`, `ready_for_review`, `queued`                                                                                                                                                                                                       | The current workflow status of the case.                                                                                                |
| **occurred_at**                    | _utc_datetime_ | ISO 8601 Timestamp                                                                                                                                                                                                                                                              | The date and time when the incident occurred.                                                                                           |
| **departure_country**              | _string_       | Free text (ISO Code or Name)                                                                                                                                                                                                                                                    | The country where the vessel departed from. Only used when there is no Place linked.                                                    |
| **departed_at**                    | _utc_datetime_ | ISO 8601 Timestamp                                                                                                                                                                                                                                                              | The date and time of departure.                                                                                                         |
| **sar_zone**                       | _enum_         | `sar1`, `sar2`, `sar3`                                                                                                                                                                                                                                                          | The SAR zone where the incident took place.                                                                                             |
| **phone_number**                   | _string_       | Free text                                                                                                                                                                                                                                                                       | Contact phone numbers of POBs.                                                                                                          |
| **authorities_details**            | _string_       | Free text                                                                                                                                                                                                                                                                       | Specific details regarding authorities involved in the event.                                                                           |
| **alerted_at**                     | _utc_datetime_ | ISO 8601 Timestamp                                                                                                                                                                                                                                                              | The date and time when the case was first alerted/recorded.                                                                             |
| **boat_type**                      | _enum_         | `unknown`, `rubber`, `wood`, `iron`, `fiberglass`, `fishing_vessel`, `other`, `sailing`                                                                                                                                                                                         | The type of boat used.                                                                                                                  |
| **boat_notes**                     | _string_       | Free text                                                                                                                                                                                                                                                                       | Additional notes describing the boat's condition or features.                                                                           |
| **boat_attributes**                | _array (text)_ | Free text list                                                                                                                                                                                                                                                                  | An array of specific attributes or tags related to the boat.                                                                            |
| **boat_condition**                 | _string_       | Free text                                                                                                                                                                                                                                                                       | The general condition of the vessel (e.g., "damaged", "seaworthy").                                                                     |
| **boat_colors**                    | _array (enum)_ | `unknown`, `black`, `blue`, `brown`, `gray`, `green`, `other`, `red`, `white`, `yellow`                                                                                                                                                                                         | An array of colors observed on the boat.                                                                                                |
| **boat_number_of_engines**         | _integer_      | Non-negative integer                                                                                                                                                                                                                                                            | Total number of engines installed on the vessel.                                                                                        |
| **boat_number_of_engines_running** | _integer_      | Non-negative integer, ≤ `boat_number_of_engines`                                                                                                                                                                                                                                | Number of engines that were running at the time of observation.                                                                         |
| **pob_total**                      | _integer_      | Non-negative integer                                                                                                                                                                                                                                                            | Total number of people on board (POB).                                                                                                  |
| **pob_total_estimated**            | _boolean_      | `true`, `false`                                                                                                                                                                                                                                                                 | Flag indicating if the total POB count is an estimate rather than a confirmed count.                                                    |
| **pob_men**                        | _integer_      | Non-negative integer                                                                                                                                                                                                                                                            | Number of adult males on board.                                                                                                         |
| **pob_women**                      | _integer_      | Non-negative integer                                                                                                                                                                                                                                                            | Number of adult females on board.                                                                                                       |
| **pob_minors**                     | _integer_      | Non-negative integer                                                                                                                                                                                                                                                            | Number of minors (children) on board.                                                                                                   |
| **pob_gender_ambiguous**           | _integer_      | Non-negative integer                                                                                                                                                                                                                                                            | Number of individuals where gender could not be determined.                                                                             |
| **pob_medical_cases**              | _integer_      | Non-negative integer                                                                                                                                                                                                                                                            | Number of people requiring medical attention.                                                                                           |
| **people_dead**                    | _integer_      | Non-negative integer                                                                                                                                                                                                                                                            | Number of fatalities recorded in this incident.                                                                                         |
| **people_missing**                 | _integer_      | Non-negative integer                                                                                                                                                                                                                                                            | Number of people currently missing after the incident.                                                                                  |
| **outcome**                        | _enum_         | `unknown`, `interception_libya`, `interception_tn`, `interception_eg`, `interception`, `rescue`, `ngo_rescue`, `afm_rescue`, `hcg_rescue`, `italy_rescue`, `merv_interception`, `merv_rescue`, `returned`, `arrived`, `autonomous`, `empty_boat`, `shipwreck`, `frontex_rescue` | The final outcome or classification of the incident.                                                                                    |
| **arrived_at**                     | _utc_datetime_ | ISO 8601 Timestamp                                                                                                                                                                                                                                                              | The date and time the vessel arrived at its destination.                                                                                |
| **place_of_arrival**               | _string_       | Free text (Deprecated)                                                                                                                                                                                                                                                          | Text description of arrival place (deprecated in favor of `arrival_id` join). Still used in cases of multiple disembarkation locations. |
| **followup_needed**                | _boolean_      | `true`, `false`                                                                                                                                                                                                                                                                 | Flag indicating if further action or follow-up is required.                                                                             |
| **source**                         | _string_       | Free text                                                                                                                                                                                                                                                                       | The origin source of the case data (e.g., "Alarmphone", "Manual Entry").                                                                |
| **urls**                           | _string_       | Free text                                                                                                                                                                                                                                                                       | Comma-separated list of external URLs related to the case.                                                                              |
| **internal_url**                   | _string_       | Free text                                                                                                                                                                                                                                                                       | URL for internal tracking or reference systems.                                                                                         |
| **chat_date**                      | _utc_datetime_ | ISO 8601 Timestamp                                                                                                                                                                                                                                                              | Date associated with chat communications regarding this case.                                                                           |
| **imported_from**                  | _string_       | Free text                                                                                                                                                                                                                                                                       | System or source from which the data was imported.                                                                                      |

---

## 2. Generated / Aggregated Fields

For analytics purposes there is a flattened view that can be used to build superset graphs more easily. It adds the following fields are computed within the view via joins and aggregations.

### Location & Coordinates

| Column Name                   | Type             | Allowed Values         | Description                                                                 |
| :---------------------------- | :--------------- | :--------------------- | :-------------------------------------------------------------------------- |
| **sar_zone** (Joined)         | _string_         | `sar1`, `sar2`, `sar3` | The SAR zone, prioritizing the case record or derived from departure place. |
| **departure_region**          | _string_         | Free text              | Country name/region derived from the `departure_place` join.                |
| **arrival_country**           | _string_         | Free text              | Country name derived from the `arrival_place` join.                         |
| **place_of_arrival** (Joined) | _string_         | Free text              | Specific place name at arrival, derived from `arrival_place`.               |
| **place_of_departure**        | _string_         | Free text              | Specific place name at departure, derived from `departure_place`.           |
| **first_known_timestamp**     | _utc_datetime_   | ISO 8601 Timestamp     | The earliest recorded timestamp for the case's GPS positions.               |
| **first_known_lon**           | _float (double)_ | -180 to 180            | Longitude of the first known position point.                                |
| **first_known_lat**           | _float (double)_ | -90 to 90              | Latitude of the first known position point.                                 |
| **last_known_timestamp**      | _utc_datetime_   | ISO 8601 Timestamp     | The latest recorded timestamp for the case's GPS positions.                 |
| **last_known_lon**            | _float (double)_ | -180 to 180            | Longitude of the last known position point.                                 |
| **last_known_lat**            | _float (double)_ | -90 to 90              | Latitude of the last known position point.                                  |

### Actor & Role Aggregations

_Note: For all actor fields below, if no actors exist for that role, the name/type columns will be an empty string `''`, and boolean flags will be `false`._

| Column Name              | Type      | Allowed Values                      | Description                                                |
| :----------------------- | :-------- | :---------------------------------- | :--------------------------------------------------------- |
| **alerted_actors_names** | _string_  | Comma-separated list of Actor Names | List of names of actors who raised the alert.              |
| **alerted_actors_types** | _string_  | Comma-separated list of Actor Types | List of types (e.g., NGO, State) of alerted actors.        |
| **alerted_by_state**     | _boolean_ | `true`, `false`                     | True if at least one alerting actor is a "state".          |
| **alerted_by_ngo**       | _boolean_ | `true`, `false`                     | True if at least one alerting actor is an "NGO".           |
| **alerted_by_frontex**   | _boolean_ | `true`, `false`                     | True if at least one alerting actor is "Frontex".          |
| **alerted_by_merv**      | _boolean_ | `true`, `false`                     | True if at least one alerting actor is "MERV".             |
| **alerted_by_fishing**   | _boolean_ | `true`, `false`                     | True if at least one alerting actor is a "Fishing" entity. |

#### Assisted Actors

| Column Name               | Type      | Allowed Values                      | Description                                      |
| :------------------------ | :-------- | :---------------------------------- | :----------------------------------------------- |
| **assisted_actors_names** | _string_  | Comma-separated list of Actor Names | List of names of actors who provided assistance. |
| **assisted_actors_types** | _string_  | Comma-separated list of Actor Types | List of types of assisting actors.               |
| **assisted_by_state**     | _boolean_ | `true`, `false`                     | True if a state assisted.                        |
| **assisted_by_ngo**       | _boolean_ | `true`, `false`                     | True if an NGO assisted.                         |
| **assisted_by_frontex**   | _boolean_ | `true`, `false`                     | True if Frontex assisted.                        |
| **assisted_by_merv**      | _boolean_ | `true`, `false`                     | True if MERV assisted.                           |
| **assisted_by_fishing**   | _boolean_ | `true`, `false`                     | True if a fishing entity assisted.               |

#### Authorities Involved

| Column Name                         | Type      | Allowed Values                      | Description                                                  |
| :---------------------------------- | :-------- | :---------------------------------- | :----------------------------------------------------------- |
| **alerted_authorities_names**       | _string_  | Comma-separated list of Actor Names | List of names of authorities involved in the alert/response. |
| **alerted_authorities_types**       | _string_  | Comma-separated list of Actor Types | List of types of these authorities.                          |
| **alerted_authorities_are_state**   | _boolean_ | `true`, `false`                     | True if an authority is a state entity.                      |
| **alerted_authorities_are_ngo**     | _boolean_ | `true`, `false`                     | True if an authority is an NGO (rare but possible).          |
| **alerted_authorities_are_frontex** | _boolean_ | `true`, `false`                     | True if Frontex is an authority here.                        |
| **alerted_authorities_are_merv**    | _boolean_ | `true`, `false`                     | True if MERV is an authority here.                           |
| **alerted_authorities_are_fishing** | _boolean_ | `true`, `false`                     | True if a fishing entity acted as an authority.              |

#### Disembarkation Actors

| Column Name                  | Type      | Allowed Values                      | Description                                         |
| :--------------------------- | :-------- | :---------------------------------- | :-------------------------------------------------- |
| **disembarked_actors_names** | _string_  | Comma-separated list of Actor Names | List of names of actors involved in disembarkation. |
| **disembarked_actors_types** | _string_  | Comma-separated list of Actor Types | List of types of these actors.                      |
| **disembarked_by_state**     | _boolean_ | `true`, `false`                     | True if a state handled disembarkation.             |
| **disembarked_by_ngo**       | _boolean_ | `true`, `false`                     | True if an NGO handled it.                          |
| **disembarked_by_frontex**   | _boolean_ | `true`, `false`                     | True if Frontex handled it.                         |
| **disembarked_by_merv**      | _boolean_ | `true`, `false`                     | True if MERV handled it.                            |
| **disembarked_by_fishing**   | _boolean_ | `true`, `false`                     | True if a fishing entity handled it.                |

#### Other Actors

| Column Name                  | Type      | Allowed Values                      | Description                                      |
| :--------------------------- | :-------- | :---------------------------------- | :----------------------------------------------- |
| **other_actors_names**       | _string_  | Comma-separated list of Actor Names | List of names for actors categorized as "Other". |
| **other_actors_types**       | _string_  | Comma-separated list of Actor Types | List of types for these actors.                  |
| **other_actors_are_state**   | _boolean_ | `true`, `false`                     | True if an "Other" actor is a state.             |
| **other_actors_are_ngo**     | _boolean_ | `true`, `false`                     | True if an "Other" actor is an NGO.              |
| **other_actors_are_frontex** | _boolean_ | `true`, `false`                     | True if Frontex is in the "Other" category.      |
| **other_actors_are_merv**    | _boolean_ | `true`, `false`                     | True if MERV is in the "Other" category.         |
| **other_actors_are_fishing** | _boolean_ | `true`, `false`                     | True if a fishing entity is in "Other".          |

#### Outcome Actors

| Column Name                    | Type      | Allowed Values                      | Description                                            |
| :----------------------------- | :-------- | :---------------------------------- | :----------------------------------------------------- |
| **outcome_actors_names**       | _string_  | Comma-separated list of Actor Names | List of names of actors involved in the final outcome. |
| **outcome_actors_types**       | _string_  | Comma-separated list of Actor Types | List of types for these actors.                        |
| **outcome_actors_are_state**   | _boolean_ | `true`, `false`                     | True if a state was involved in the outcome.           |
| **outcome_actors_are_ngo**     | _boolean_ | `true`, `false`                     | True if an NGO was involved in the outcome.            |
| **outcome_actors_are_frontex** | _boolean_ | `true`, `false`                     | True if Frontex was involved in the outcome.           |
| **outcome_actors_are_merv**    | _boolean_ | `true`, `false`                     | True if MERV was involved in the outcome.              |
| **outcome_actors_are_fishing** | _boolean_ | `true`, `false`                     | True if a fishing entity was involved in the outcome.  |

### Events & Tags

| Column Name      | Type     | Allowed Values                    | Description                                                                        |
| :--------------- | :------- | :-------------------------------- | :--------------------------------------------------------------------------------- |
| **events_texts** | _string_ | Free text (semicolon separated)   | Concatenated body text of all events associated with the case, separated by `;`.   |
| **tags**         | _string_ | Comma-separated list of Tag Names | List of tag names associated with the case. Returns empty string if no tags exist. |
