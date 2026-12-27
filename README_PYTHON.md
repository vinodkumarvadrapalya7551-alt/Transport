# NammaTransit Python Web App

This Flask version serves the existing browser interface and implements its API in Python. It uses the Bengaluru sample stops, routes, facilities, and alerts from the project's existing seed data, copied into `python_app/seed_data.py`.

## Run it

From the repository root in PowerShell:

```powershell
python -m pip install -r python_app/requirements.txt
python python_app/app.py
```

Open <http://localhost:8081>.

The demo commuter is `user@transit.demo` / `user123`; the web admin is `admin@transit.demo` / `admin123`.

The sample accounts, favorites, and admin edits are stored in memory and reset when the Python server restarts. Sample transit schedules and route information are illustrative. Worldwide place search and road directions use OpenStreetMap Nominatim and OSRM when internet access is available.

## Deploy to Vercel

The repository root contains the Flask entrypoint configuration and dependency manifest. In Vercel, set **Root Directory** to the repository root (not `python_app`), then redeploy the project from the latest `main` commit. `vercel.json` includes the existing preview HTML in the Python function bundle so the Flask `/` route can serve it.
