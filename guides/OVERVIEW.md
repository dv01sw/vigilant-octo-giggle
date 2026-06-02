# FEATURES

_Civil Case Manager_ is a real-time case management platform designed for the humanitarian sector to manage cases, track vessel and aircraft movements, and process and log incoming events. Built with Elixir, Phoenix, and LiveView, it provides a robust solution for situational awareness and data management.

<div style="display: flex; justify-content: space-between;">
  <img src="../screenshots/Map.png" width="48%" />
  <img src="../screenshots/Form.png" width="48%" />
</div>

## Key Features

- **Case Management**: Tracking of cases, including a variety of metadata fields, linking involved assets (vessels, aircraft, etc) to specific cases, adding log entries to cases to document case history as it develops.
- **Geospatial Intelligence**: Show cases with surrounding assets on a map in real-time. Define operational zones, create geofenced alerts and manage places of interest.
- **Event Automation**: Configurable worker services (currently connectors to E-Mail (IMAP), Slack, Mattermost, Positions providers) that automatically ingest information and match it to relevant cases, to reduce workload and repetitive tasks when documenting.
- **Real-time Collaboration**: Changes done by any user are pushed immediately to all other connected clients. Vessels and aircraft are updated in real time on the map.

## Components

### Case Management

Users can add cases using a variety of metadata fields. Forms include validations while typing, preventing entry of erroneous data. Sanity checks on a number of important fields are defined. Other relations can be added in auto completing dropdown fields (linking a Case to a certain Place, to an Actor, etc). Free form chat messages can be attached to the case, as well as structured log entries such as Emails.

Cases can be quickly filtered by common parameters, such as involved actors, outcome, dates, etc. A dashboard provides an overview of current open cases, while the index page allows looking at all cases ever entered into the system. If needed it's possible to document into the level of individual passengers (useful for shipwrecks). Users can defined tags (including icons if desired) to allow for quick categorization of different scenarios.

Permalinking to individual cases allows for easy sharing and reference. A queue concept is available to facilitate a workflow with a first pass of documentation and a second review pass.

### Places, Actors and Zones

All Places, Actors, and Zones can be managed by the users. Users can lookup specific actors, and see cases that that actor participated in. Zones such as SRR or FIR or any other geographical region can be defined by the users, including metadata field such as responsible authorities for that sector. Duplicated actors can be merged as needed.

### LiveMap

The live map provides situational awareness in real-time. It shows aircraft and vessel positions in real-time. Vessels can be assigned to certain categories ("NGO", "State", etc) and then displayed in different ways. The map loads in ~1.5 seconds on a typical residential Internet connection. Cases entered appear immediately on all connected clients through a WebSocket connection.

Rendering happens on the GPU even on mobile, creating a smooth and fast navigation. Different base layers (territorial sea limits, SRR regions, oil rigs) can be toggled by the user, or additional ones added as GeoJSON. The map is available both in light as well as in dark mode, optimized for bridge use at night.

A number of built-in tools helps to understand the current situation. Distances and bearings can be measured. Tracks of any vessel can be inspected to find out when a maneuver was driven. The history of all vessels and cases can be played back at accelerated speed for the last 48 hours. A settings window allows the user to set timezone preferences and specify track length for individual categories of vessels.

Markers can quickly be added to the map, with custom colors and names. Positions can be in one of more than 30 common position formats (DMS, Decimal, DDMM/DDMMM etc). Markers are stored locally in the browser storage of the user and can be exported as a JSON file and shared with colleagues to load into their map. Markers JSON format is also compatible with the AP Shift Map. Foreflight flight plans can be imported and overlayed on the Map.

### User Management, Roles and Security

Different user groups can be created with fine-grained permissions: Who can read/edit/delete which type of resource or which individual resource. Roles can overlap or be super or sub-sets. User accounts can be automatically marked disabled if not active for a certain time.

### API

A REST JSON API can be enabled for all resources, using Bearer Token Auth. API access can be limited to specific accounts. See the [REST API Documentation](REST_API.md) for more details.

## Integrations

CaseManager is not an isolated App, but has a number of built-in and production tested integrations. This allows it to share data with a whole ecosystem of other apps and tools that can be mixed and matched by the users.

### BoatReportApp

Boat Report is an iOS/Android app that allows for quick classification of distress cases. Users are led through a number of sections to assess key information about a case with a minimum need for typing. Boat Report works fully offline and can submit and receive information about distress cases over HTTPS or over Iridium satellite network.

Cases submitted through BoatReport show up directly both in the Case Management section as well as on the live map.

### Mails

Case Manager can create IMAP Idle (Push message) connections to an arbitrary number of email servers. Filters and pattern matchers can be defined to trigger actions like attaching incoming messages to specific cases, create new cases as needed, etc.

Additionally E-Mails can be pre-populated with the structured data from the Case Manager, to enable users to quickly share key points with other actors or alert authorities about cases. Templates can be completely customized by users, including the possibility to automatically assign recipients based on the last known position of the case.

### Mattermost/Slack

Case Manager can listen and post into Slack or Mattermost channels, to notify about new cases, new incoming information or to listen to specific threads and log posts on these threads onto specific cases. Batch import of threads is possible as well.

### SARchive

Case Manager speaks the same Database "language" as the SARchive and the Reporting tool. This means that if wanted it can be directly connected to an analytics platform which can provide aggregated statistics on user-specified time periods as they come in.

### Accessibility

- Passes WCAG 2.2 AA (Web Content Accessibility Guidelines, Version 2.2, Level AA) Guidelines, including:
  - Minimum contrasts
  - Screen reader accessibility
  - Keyboard only navigation
  - (Checked by AXE and WAVE tools)
- Central functionality of website ensured even without Javascript.

## Technical Details

CaseManager is built using the Phoenix Framework, which provides a powerful and flexible web development framework. It's executed on the Erlang VM, which was created to create scalable and fault-tolerant realtime systems. It can be deployed on x86 or ARM systems, running directly or inside a container engine such as Podman and Docker.

All critical paths of the application are covered by extensive unit tests. The website is rendered progressively, full markup is sent to the Client on the GET request, then a WebSocket connection is established and updates are sent as diffs over the wire. This enables graceful degradation in case Javascript is not supported and helps with accessibility. All requests are authenticated and validated by multiple layers in the backend so that the application can be deployed without VPN.

### Requirements

- Erlang/OTP 24 or later
- Elixir 1.18 or later
- PostgreSQL 14 or later with PostGIS installed.
- 512 MB RAM suggested. Can run also with 256MB.
- 200 MB Storage (when using Docker).
