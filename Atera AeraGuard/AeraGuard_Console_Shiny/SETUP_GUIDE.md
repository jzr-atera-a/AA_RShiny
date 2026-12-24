# AeraGuard Console: set-up guide

## 1. Install R packages (once)

```r
install.packages(c("shiny", "shinydashboard", "R6", "yaml", "jsonlite", "DT", "leaflet", "htmltools", "plotly",
                   "digest", "httr", "later", "testthat"))
# Optional, each gates its own features:
install.packages(c("websocket",            # real hub live feed (else demo hub only)
                   "bigrquery", "gargle",   # BigQuery
                   "googledrive"))          # Drive folders and uploads
```

## 1b. Python for the detector lab (AI · Detector)

```
python -m venv python_backend/.venv
python_backend/.venv/bin/pip install -r python_backend/requirements.txt      # Windows: python_backend\.venv\Scripts\pip
```

The console finds `python_backend/.venv` by itself (or set `ai.python_path` / `AERAGUARD_PYTHON`). For an NVIDIA
GPU install the CUDA build of PyTorch first. AI · Detector > Python and models > Check confirms it. The first
training run downloads the pretrained base model (about 5 MB) from the Ultralytics releases on GitHub.

## 1c. Python for the open-tools lab (Lab · Open tools, SAPIENT check)

```
pip install -r python_backend/requirements-lab.txt
```

In the same Python as 1b. Check in Lab > Licences > Check. For the official SAPIENT test, install the Dstl
BSI Flex 335 v2 Test Harness on a Windows PC (github.com/dstl/BSI-Flex-335-v2-Test-Harness, needs .NET 6 and
PostgreSQL) and point M1 > SAPIENT check at it (sensor port 14000 by default).

## 1d. The Jetson node on the Wi-Fi (Jetson · Live)

The Jetson runs `aeraguard_jetson` (its own zip and README). On the console's computer you need:

- the `websocket` R package
- `python3` for the "Find Jetsons" search (standard library only)

On the Jetson:

```
python3 -m aeraguard_node make-token
```

```
python3 -m aeraguard_node fingerprint
```

Then open Jetson · Live > Connect in the console:

1. Find Jetsons (or type its IP).
2. Check, and compare the fingerprint with the one the Jetson printed.
3. Type the token.
4. Trust, pin and connect.

Set `AERAGUARD_HUB_TOKEN` before starting the console so the token does not need typing again; the console never
writes it to disk.

If "Find Jetsons" finds nothing, the Wi-Fi may isolate clients (guest networks, "AP isolation"); type the IP.

## 1e. The test drone (Jetson · Live > Test flights)

The controller needs only Python 3.8+ (standard library) and the R package `processx`. Without a drone, choose
**Simulator** and press Connect.

With a **Tello EDU or RoboMaster TT** on the site Wi-Fi (beside the Jetson):

1. Switch the drone on and join this computer to its own Wi-Fi (TELLO-xxxxxx).
2. Choose "Tello on its own Wi-Fi", Connect, and in Manual control send nothing yet.
3. To put it on the site Wi-Fi once, use any UDP tool to send `command` then `ap <ssid> <password>` to
   192.168.10.1:8889 (the drone restarts and joins the network; give it a fixed address on the router).
4. Back on the site Wi-Fi, choose "Tello EDU / RoboMaster TT on the site Wi-Fi", type its address and Connect.

With a **plain Tello**: it has no station mode. Join the computer to TELLO-xxxxxx with a second (USB) Wi-Fi
adapter, keep the main adapter on the site Wi-Fi, and choose "Tello on its own Wi-Fi".

The computer must accept UDP on port 8890 (drone state) from the drone. If Connect says "no state yet", allow
Rscript / Python through the firewall for private networks.

Before flying: set the launch point (Launch E/N or click the map) and the direction the drone's nose faces at
takeoff, the geofence and ceiling, then Plan and check, then Preflight check. UK: the operator needs a CAA Operator ID
and the pilot a Flyer ID (camera drone, even under 250 g); fly in sight and away from people; at Hurn, only with
QinetiQ's range authorisation.

## 1f. The Meta Quest 3 (Meta Quest · 3D)

1. Quest 3D tab > Start. The tab shows the address and the certificate fingerprint.
2. The Quest 3 on the same Wi-Fi: open the Quest Browser, type the address (with the part after #).
3. First time only: the browser warns about the certificate. Compare the fingerprint, then Advanced > Proceed.
4. Enter AR (passthrough) or Enter VR.

If the headset cannot reach the address, the computer's firewall must allow incoming TCP 8450 on the private
network (or pick another port on the tab). The certificate is made with the Python package `cryptography` if
installed (`pip install cryptography`), otherwise with `openssl`. It stays in data/quest/certs.

## 2. Settings

`config/console_config.yml`, or environment variables (better for tokens and keys):

| Setting | Variable |
|---|---|
| Demo hub on/off | `AERAGUARD_DEMO` |
| Site (`hurn_test_range` or `demo_range_a`) | `AERAGUARD_SITE` |
| Hub live feed URL | `AERAGUARD_HUB_URL` |
| Hub token | `AERAGUARD_HUB_TOKEN` |
| Hub certificate pin (SHA-256, or a PEM file) | `AERAGUARD_HUB_CERT_SHA256`, `AERAGUARD_HUB_CERT_PEM` |
| Folder for files from the Save bar | `ATERA_SAVE_DIR` (default `data/Saved`) |
| Session log folder | `ATERA_LOG_DIR` (default `data/logs`) |
| Your name | `AERAGUARD_PERSON` |
| Google project / dataset / Drive folder / Map Tiles key | `AERAGUARD_GCP_PROJECT`, `AERAGUARD_BQ_DATASET`, `AERAGUARD_DRIVE_ROOT`, `AERAGUARD_MAPS_KEY` |
| Records folder | `AERAGUARD_DATA_DIR` |
| Python for the detector lab | `AERAGUARD_PYTHON` |
| Sign-in on/off, users (`name:sha256,...`) | `AERAGUARD_AUTH`, `AERAGUARD_USERS` |
| Automatic BigQuery uploads | `AERAGUARD_AUTO_BQ` |

Make a password hash: `Rscript -e 'cat(digest::digest("the password", algo = "sha256", serialize = FALSE))'`.

Everything can also be changed for the running console in Connections > Hub and Connections > Google.

## 3. Start

```r
shiny::runApp(".")
```

Open http://localhost:3838. Other screens on the network: http://<this PC's address>:3838 (every screen sees the
same alerts). Click the page once so the browser allows the alert beep; allow notifications when asked.

## 4. Google (optional)

1. Connections > Google: project (Atera Analytics'), dataset `aeraguard`, location `europe-west2`, Save.
2. Sign in (browser), then Create tables (15 tables, 2 views, same as the phone).
3. Send alerts and evidence (demo rows are flagged `demo = true`).
4. Drive: paste the shared AeraGuard folder id, Create the six project folders.
5. Maps: a Map Tiles API key gives Google base maps; without one the maps use Esri imagery and OpenStreetMap.

## 5. Tests

```
Rscript tests/testthat.R
```

Browser tests (optional; need Python with `pip install playwright` and Chrome). Start the console, then:

```
python tests/e2e_console.py http://127.0.0.1:3838 e2e_shots
```

Jetson tests, against a running Jetson node (or `python3 -m aeraguard_node run --simulate` on any PC):

```
AERAGUARD_TEST_JETSON_URL=wss://<jetson>:8444/live AERAGUARD_TEST_JETSON_TOKEN=<token> Rscript tests/testthat.R
```

```
python tests/e2e_jetson.py http://127.0.0.1:3838 e2e_shots <jetson-ip> 8444 <token>
```

Test flights in the browser (drone simulator, no drone needed):

```
python tests/e2e_drone.py http://127.0.0.1:3838 e2e_shots
```

Drone controller tests:

```
python -m pytest -q python_backend/drone/test_drone.py
```

```
python python_backend/aeraguard_drone.py selftest
```

Quest viewer in the browser (headless Chrome with WebGL):

```
python tests/e2e_quest.py http://127.0.0.1:3838 e2e_shots
```

Animated diagrams in the browser:

```
python tests/e2e_story.py http://127.0.0.1:3838 e2e_shots
```

For the sign-in test, start the console with `AERAGUARD_AUTH=true` and a test user, then
`python tests/e2e_signin.py http://127.0.0.1:3838 <test password>`.

## 6. Sharing a plan with the phone

Equipment > Download plan (JSON) gives the same file as the phone's "Copy plan"; Load accepts either.
