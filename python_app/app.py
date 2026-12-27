"""Python/Flask edition of the NammaTransit local web application.

Run from the repository root with: python python_app/app.py
The existing preview HTML is served as the browser UI; all app APIs below are
implemented in Python and use the project's bundled Bengaluru sample dataset.
"""

from __future__ import annotations

import json
import math
import os
import urllib.error
import urllib.parse
import urllib.request
from copy import deepcopy
from pathlib import Path

from flask import Flask, jsonify, request, send_file

if __package__:
    from .seed_data import DATA
else:
    from seed_data import DATA

ROOT = Path(__file__).resolve().parents[1]
WEB_ENTRY = Path(__file__).resolve().with_name("index.html")
CITY_NAME = DATA["CITY_NAME"]
CITY_CENTER = DATA["CITY_CENTER"]
app = Flask(__name__)
next_id = 100


def new_id(prefix: str) -> str:
    global next_id
    next_id += 1
    return f"{prefix}_{next_id}"


def haversine_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    radians = math.radians
    d_lat, d_lng = radians(lat2 - lat1), radians(lng2 - lng1)
    a = math.sin(d_lat / 2) ** 2 + math.cos(radians(lat1)) * math.cos(radians(lat2)) * math.sin(d_lng / 2) ** 2
    return round(6371 * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a)), 2)


def walking_minutes(distance: float) -> int:
    return max(1, round(distance / 4.5 * 60))


def compass_direction(lat1: float, lng1: float, lat2: float, lng2: float) -> str:
    d_lng, r1, r2 = math.radians(lng2 - lng1), math.radians(lat1), math.radians(lat2)
    y = math.sin(d_lng) * math.cos(r2)
    x = math.cos(r1) * math.sin(r2) - math.sin(r1) * math.cos(r2) * math.cos(d_lng)
    degrees = (math.degrees(math.atan2(y, x)) + 360) % 360
    return ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][round(degrees / 45) % 8]


stops = []
for index, item in enumerate(DATA["SAMPLE_STOPS"], 1):
    stops.append({**deepcopy(item), "id": f"stop_{index}", "_id": f"stop_{index}", "isSampleData": True})
stop_by_code = {stop["code"]: stop for stop in stops}
routes = []
for index, item in enumerate(DATA["SAMPLE_ROUTES"], 1):
    route = {**deepcopy(item), "id": f"route_{index}", "_id": f"route_{index}", "active": True, "isSampleData": True}
    route["stops"] = [
        {"stop": stop_by_code[entry["code"]], "order": position,
         "cumulativeDistanceKm": entry["km"], "cumulativeMinutes": entry["min"]}
        for position, entry in enumerate(item["stops"], 1) if entry["code"] in stop_by_code
    ]
    routes.append(route)
facilities = [
    {**deepcopy(item), "id": f"fac_{index}", "_id": f"fac_{index}", "isSampleData": True}
    for index, item in enumerate(DATA["SAMPLE_FACILITIES"], 1)
]
alerts = [
    {**deepcopy(item), "id": f"alert_{index}", "_id": f"alert_{index}", "active": True, "isSampleData": True}
    for index, item in enumerate(DATA["SAMPLE_ALERTS"], 1)
]
maj, wfd = stop_by_code.get("MAJ", stops[0]), stop_by_code.get("WFD", stops[-1])
jyn, ecy = stop_by_code.get("JYN", stops[0]), stop_by_code.get("ECY", stops[-1])
users = [
    {"id": "user_1", "name": "Demo Commuter", "email": "user@transit.demo", "password": "user123", "role": "user",
     "favorites": [{"id": "fav_1", "label": "Home to Whitefield Office", "fromStopId": maj["id"], "toStopId": wfd["id"],
                    "fromName": maj["name"]["en"], "toName": wfd["name"]["en"], "estimatedFare": 60, "estimatedMinutes": 43},
                   {"id": "fav_2", "label": "South City Weekend", "fromStopId": jyn["id"], "toStopId": ecy["id"],
                    "fromName": jyn["name"]["en"], "toName": ecy["name"]["en"], "estimatedFare": 35, "estimatedMinutes": 62}],
     "totalTripsLogged": 14, "totalMoneySavedInr": 1620, "totalCo2SavedKg": 27.9},
    {"id": "user_2", "name": "Transit Admin", "email": "admin@transit.demo", "password": "admin123", "role": "admin",
     "favorites": [], "totalTripsLogged": 0, "totalMoneySavedInr": 0, "totalCo2SavedKg": 0},
]

VEHICLE_RATES = {
    "car_petrol": {"label": "Petrol Car", "costPerKmInr": 12.0, "co2KgPerKm": 0.192},
    "car_diesel": {"label": "Diesel Car", "costPerKmInr": 9.8, "co2KgPerKm": 0.171},
    "scooter": {"label": "Petrol Scooter/Bike", "costPerKmInr": 4.5, "co2KgPerKm": 0.084},
}


def public_user(user: dict) -> dict:
    return {"id": user["id"], "name": user["name"], "email": user["email"], "role": user["role"],
            "favorites": user["favorites"], "totalTripsLogged": user["totalTripsLogged"],
            "totalMoneySavedInr": round(user["totalMoneySavedInr"]), "totalCo2SavedKg": round(user["totalCo2SavedKg"], 2)}


def current_user() -> dict | None:
    token = request.headers.get("Authorization", "")
    token = token[7:].strip() if token.startswith("Bearer ") else ""
    return next((user for user in users if user["id"] == token), None)


def format_route(route: dict) -> dict:
    return {"id": route["id"], "code": route["code"], "name": route["name"], "mode": route["mode"],
            "operator": route.get("operator", ""), "colorHex": route.get("colorHex", "#1565C0"),
            "description": route.get("description", ""), "schedule": route.get("schedule", {}),
            "fare": route.get("fare", {}), "active": route.get("active", True),
            "stops": [{"order": entry["order"], "cumulativeDistanceKm": entry["cumulativeDistanceKm"],
                       "cumulativeMinutes": entry["cumulativeMinutes"], "stop": {k: entry["stop"].get(k) for k in
                           ("id", "code", "name", "type", "area", "lat", "lng", "wheelchairAccessible")}}
                      for entry in route["stops"] if entry.get("stop")]}


def distance_fields(item: dict, lat: float, lng: float) -> dict:
    distance = haversine_km(lat, lng, item["lat"], item["lng"])
    return {**item, "distanceKm": distance, "walkingMinutes": walking_minutes(distance),
            "direction": compass_direction(lat, lng, item["lat"], item["lng"])}


def fare_for(route: dict, distance: float) -> float:
    rule = route.get("fare") or {}
    base = float(rule.get("baseFare", 10))
    return min(float(rule.get("maxFare", 100)), max(base, round(base + distance * float(rule.get("perKmRate", 2)))))


def route_leg(route: dict, start_index: int, end_index: int) -> dict:
    entries = route["stops"][start_index:end_index + 1] if start_index <= end_index else list(reversed(route["stops"][end_index:start_index + 1]))
    first, last = route["stops"][start_index], route["stops"][end_index]
    distance = round(abs(last["cumulativeDistanceKm"] - first["cumulativeDistanceKm"]), 2)
    minutes = max(2, round(abs(last["cumulativeMinutes"] - first["cumulativeMinutes"])))
    path_stops = [{k: entry["stop"].get(k) for k in ("id", "code", "name", "lat", "lng")} for entry in entries]
    schedule = route.get("schedule") or {}
    return {"mode": route["mode"], "routeId": route["id"], "routeCode": route["code"], "routeName": route["name"],
            "operator": route.get("operator", ""), "colorHex": route.get("colorHex", "#1565C0"),
            "fromStop": path_stops[0], "toStop": path_stops[-1], "stopCount": len(path_stops),
            "intermediateStops": [stop["name"] for stop in path_stops[1:-1]], "distanceKm": distance,
            "durationMinutes": minutes, "fareInr": fare_for(route, distance),
            "nextDepartureMinutes": max(2, round(schedule.get("frequencyMinutes", 10) / 2)),
            "frequencyMinutes": schedule.get("frequencyMinutes", 10),
            "polyline": [{"lat": stop["lat"], "lng": stop["lng"]} for stop in path_stops]}


def walk_leg(start: dict, end: dict) -> dict:
    distance = round(haversine_km(start["lat"], start["lng"], end["lat"], end["lng"]) * 1.25, 2)
    def point(stop: dict) -> dict:
        return {k: stop.get(k) for k in ("id", "code", "name", "lat", "lng")}
    return {"mode": "walk", "routeId": None, "routeCode": "WALK",
            "routeName": {"en": "Walking", "hi": "पैदल", "kn": "ನಡಿಗೆ"}, "operator": "Pedestrian",
            "colorHex": "#2E7D32", "fromStop": point(start), "toStop": point(end), "stopCount": 2,
            "intermediateStops": [], "distanceKm": distance, "durationMinutes": walking_minutes(distance),
            "fareInr": 0, "nextDepartureMinutes": 0, "frequencyMinutes": 0,
            "polyline": [{"lat": start["lat"], "lng": start["lng"]}, {"lat": end["lat"], "lng": end["lng"]}]}


def journey_option(index: int, category: str, legs: list, vehicle_type: str) -> dict:
    transit = [leg for leg in legs if leg["mode"] != "walk"]
    transfers = max(0, len(transit) - 1)
    distance = round(sum(leg["distanceKm"] for leg in legs), 2)
    fare = sum(leg["fareInr"] for leg in legs)
    rate = VEHICLE_RATES.get(vehicle_type, VEHICLE_RATES["car_petrol"])
    private_cost = round(distance * rate["costPerKmInr"])
    private_co2 = distance * rate["co2KgPerKm"]
    transit_co2 = sum(leg["distanceKm"] * {"bus": .052, "metro": .029, "walk": 0}.get(leg["mode"], .04) for leg in legs)
    return {"id": f"opt_{index}", "signature": "|".join(f"{leg['mode']}:{leg['routeCode']}:{leg['fromStop']['code']}->{leg['toStop']['code']}" for leg in legs),
            "category": category, "durationMinutes": sum(leg["durationMinutes"] for leg in legs) + transfers * 5,
            "transferWaitMinutes": transfers * 5, "distanceKm": distance, "fareInr": fare, "transfers": transfers,
            "modes": list(dict.fromkeys(leg["mode"] for leg in legs)), "legs": legs,
            "savings": {"vehicleType": vehicle_type if vehicle_type in VEHICLE_RATES else "car_petrol",
                        "vehicleLabel": rate["label"], "privateVehicleCostInr": private_cost, "transitFareInr": fare,
                        "moneySavedInr": max(0, private_cost - fare), "privateCo2Kg": round(private_co2, 2),
                        "transitCo2Kg": round(transit_co2, 2), "co2SavedKg": round(max(0, private_co2 - transit_co2), 2)}}


def plan_local(start: dict, end: dict, sort_by: str, vehicle_type: str) -> list:
    if start["id"] == end["id"]:
        return []
    options = []
    start_routes, end_routes = [], []
    for route in routes:
        for index, entry in enumerate(route["stops"]):
            if entry["stop"]["id"] == start["id"]:
                start_routes.append((route, index))
            if entry["stop"]["id"] == end["id"]:
                end_routes.append((route, index))
    for first_route, first_index in start_routes:
        for second_route, second_index in end_routes:
            if first_route["id"] == second_route["id"] and first_index != second_index:
                options.append(journey_option(len(options) + 1, first_route["mode"],
                                              [route_leg(first_route, first_index, second_index)], vehicle_type))
    for first_route, first_index in start_routes:
        for mid_index, entry in enumerate(first_route["stops"]):
            if mid_index == first_index or entry["stop"]["id"] in (start["id"], end["id"]):
                continue
            for second_route, second_index in end_routes:
                if first_route["id"] == second_route["id"]:
                    continue
                second_mid = next((i for i, candidate in enumerate(second_route["stops"])
                                   if candidate["stop"]["id"] == entry["stop"]["id"]), None)
                if second_mid is None or second_mid == second_index:
                    continue
                legs = [route_leg(first_route, first_index, mid_index), route_leg(second_route, second_mid, second_index)]
                category = "combined" if legs[0]["mode"] != legs[1]["mode"] else legs[0]["mode"]
                if not any(option["signature"] == "|".join(f"{leg['mode']}:{leg['routeCode']}:{leg['fromStop']['code']}->{leg['toStop']['code']}" for leg in legs) for option in options):
                    options.append(journey_option(len(options) + 1, category, legs, vehicle_type))
                if len(options) >= 10:
                    break
    options.append(journey_option(len(options) + 1, "walk", [walk_leg(start, end)], vehicle_type))
    if sort_by == "cheapest":
        options.sort(key=lambda option: (option["category"] == "walk" and option["distanceKm"] > 3, option["fareInr"], option["durationMinutes"]))
    elif sort_by == "fewest_transfers":
        options.sort(key=lambda option: (option["category"] == "walk" and option["distanceKm"] > 3, option["transfers"], option["durationMinutes"]))
    else:
        options.sort(key=lambda option: (option["durationMinutes"], option["fareInr"]))
    for index, option in enumerate(options, 1):
        option["id"] = f"opt_{index}"
        option["recommended"] = index == 1
    return options


def resolve_location(body: dict, prefix: str) -> tuple[dict | None, bool]:
    stop_id, lat, lng = body.get(f"{prefix}StopId"), body.get(f"{prefix}Lat"), body.get(f"{prefix}Lng")
    if stop_id:
        stop = next((item for item in stops if item["id"] == str(stop_id)), None)
        if stop:
            return stop, False
    if lat is None or lng is None:
        return None, False
    lat, lng = float(lat), float(lng)
    if abs(lat - CITY_CENTER["lat"]) > .5 or abs(lng - CITY_CENTER["lng"]) > .5:
        name = body.get(f"{prefix}Name") or f"{lat:.3f}, {lng:.3f}"
        return {"id": str(stop_id or f"world_{lat}_{lng}"), "code": "WLD",
                "name": {"en": name, "hi": name, "kn": name}, "lat": lat, "lng": lng}, True
    nearest = min(stops, key=lambda stop: haversine_km(lat, lng, stop["lat"], stop["lng"]))
    if haversine_km(lat, lng, nearest["lat"], nearest["lng"]) <= 15:
        return nearest, False
    name = body.get(f"{prefix}Name") or f"{lat:.3f}, {lng:.3f}"
    return {"id": str(stop_id or f"world_{lat}_{lng}"), "code": "LOC",
            "name": {"en": name, "hi": name, "kn": name}, "lat": lat, "lng": lng}, True


def external_json(url: str, timeout: int = 12) -> dict:
    req = urllib.request.Request(url, headers={"User-Agent": "NammaTransit-Python/1.0 (local demo)"})
    with urllib.request.urlopen(req, timeout=timeout) as response:
        return json.loads(response.read().decode("utf-8"))


@app.after_request
def add_headers(response):
    response.headers["Access-Control-Allow-Origin"] = "*"
    response.headers["Access-Control-Allow-Headers"] = "Content-Type, Authorization"
    response.headers["Access-Control-Allow-Methods"] = "GET, POST, PUT, PATCH, DELETE, OPTIONS"
    return response


@app.route("/", methods=["GET"])
@app.route("/index.html", methods=["GET"])
def index():
    if WEB_ENTRY.is_file():
        return send_file(WEB_ENTRY)
    return send_file(ROOT / "preview" / "index.html")


@app.route("/manifest.json", methods=["GET"])
def manifest():
    f = Path(__file__).resolve().with_name("manifest.json")
    return send_file(f, mimetype="application/manifest+json")


@app.route("/sw.js", methods=["GET"])
def service_worker():
    f = Path(__file__).resolve().with_name("sw.js")
    resp = send_file(f, mimetype="application/javascript")
    resp.headers["Service-Worker-Allowed"] = "/"
    return resp


@app.route("/static/icon-<size>.png", methods=["GET"])
def icon(size):
    import io, struct, zlib
    dim = int(size) if size.isdigit() else 192
    # Generate a minimal solid-color PNG programmatically (no Pillow needed)
    def png(w, h, r, g, b):
        raw = b'\x00' + bytes([r, g, b, 255] * w)
        lines = raw * h
        def chunk(tag, data):
            c = zlib.crc32(tag + data) & 0xffffffff
            return struct.pack('>I', len(data)) + tag + data + struct.pack('>I', c)
        ihdr = struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)
        idat = zlib.compress(lines)
        return b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', ihdr) + chunk(b'IDAT', idat) + chunk(b'IEND', b'')
    data = png(dim, dim, 15, 76, 129)
    return app.response_class(data, mimetype='image/png')


@app.route("/api/health", methods=["GET"])
def health():
    return jsonify(status="ok", mode="python-flask (in-memory sample data)", city=CITY_NAME, center=CITY_CENTER)


@app.route("/api/auth/login", methods=["POST"])
def login():
    body = request.get_json(silent=True) or {}
    email = str(body.get("email", "")).strip().lower()
    user = next((item for item in users if item["email"].lower() == email and item["password"] == body.get("password")), None)
    return (jsonify(error="Invalid email or password."), 401) if not user else jsonify(token=user["id"], user=public_user(user))


@app.route("/api/auth/register", methods=["POST"])
def register():
    body = request.get_json(silent=True) or {}
    name, email, password = body.get("name"), str(body.get("email", "")).strip().lower(), body.get("password")
    if not name or not email or not password:
        return jsonify(error="Name, email, and password are required."), 400
    if any(user["email"].lower() == email for user in users):
        return jsonify(error="Email already exists."), 409
    user = {"id": new_id("user"), "name": str(name).strip(), "email": email, "password": str(password), "role": "user",
            "favorites": [], "totalTripsLogged": 0, "totalMoneySavedInr": 0, "totalCo2SavedKg": 0}
    users.append(user)
    return jsonify(token=user["id"], user=public_user(user)), 201


@app.route("/api/auth/me", methods=["GET"])
def me():
    user = current_user()
    return (jsonify(error="Please log in."), 401) if not user else jsonify(user=public_user(user))


@app.route("/api/stops", methods=["GET"])
def list_stops():
    lat, lng = request.args.get("lat", type=float), request.args.get("lng", type=float)
    query, kind = request.args.get("q", "").strip().lower(), request.args.get("type")
    found = [item for item in stops if (not kind or item["type"] == kind) and
             (not query or query in item["code"].lower() or query in item["area"].lower() or
              any(query in str(value).lower() for value in item["name"].values()))]
    output = [distance_fields(item, lat, lng) if lat is not None and lng is not None else item for item in found]
    if lat is not None and lng is not None:
        output.sort(key=lambda item: item["distanceKm"])
    limit = request.args.get("limit", type=int)
    return jsonify(stops=output[:limit] if limit and limit > 0 else output)


@app.route("/api/stops/<stop_id>", methods=["GET"])
def stop_detail(stop_id):
    stop = next((item for item in stops if item["id"] == stop_id), None)
    if not stop:
        return jsonify(error="Stop not found."), 404
    serving = [format_route(route) for route in routes if any(entry["stop"]["id"] == stop_id for entry in route["stops"])]
    return jsonify(stop=stop, routes=serving)


@app.route("/api/routes", methods=["GET"])
def list_routes():
    mode = request.args.get("mode")
    output = [route for route in routes if (not mode or mode == "all" or route["mode"] == mode)]
    return jsonify(routes=[format_route(route) for route in output])


@app.route("/api/facilities/nearby", methods=["GET"])
def nearby_facilities():
    lat = request.args.get("lat", type=float) or CITY_CENTER["lat"]
    lng = request.args.get("lng", type=float) or CITY_CENTER["lng"]
    kind = request.args.get("type", "all")
    output = [distance_fields(item, lat, lng) for item in facilities if kind == "all" or item["type"] == kind]
    output.sort(key=lambda item: item["distanceKm"])
    return jsonify(facilities=output)


@app.route("/api/alerts", methods=["GET"])
def list_alerts():
    return jsonify(alerts=[item for item in alerts if item.get("active")])


@app.route("/api/journey/plan", methods=["POST"])
def plan_journey():
    body = request.get_json(silent=True) or {}
    start, start_world = resolve_location(body, "from")
    end, end_world = resolve_location(body, "to")
    if not start or not end:
        return jsonify(error="Select valid start and destination locations."), 400
    if start["id"] == end["id"]:
        return jsonify(error="Start and destination must differ."), 400
    global_estimate = start_world or end_world
    if global_estimate:
        distance = haversine_km(start["lat"], start["lng"], end["lat"], end["lng"]) * 1.35
        legs = [{"mode": "bus", "routeId": None, "routeCode": "EST", "routeName": {"en": "Estimated bus journey", "hi": "अनुमानित बस यात्रा", "kn": "ಅಂದಾಜು ಬಸ್ ಪ್ರಯಾಣ"},
                 "operator": "Estimate", "colorHex": "#1565C0", "fromStop": {k: start.get(k) for k in ("id", "code", "name", "lat", "lng")},
                 "toStop": {k: end.get(k) for k in ("id", "code", "name", "lat", "lng")}, "stopCount": 2, "intermediateStops": [],
                 "distanceKm": round(distance, 2), "durationMinutes": max(10, round(distance * 2.5)), "fareInr": round(distance * 18),
                 "nextDepartureMinutes": 15, "frequencyMinutes": 30, "polyline": [{"lat": start["lat"], "lng": start["lng"]}, {"lat": end["lat"], "lng": end["lng"]}]}]
        options = [journey_option(1, "bus", legs, body.get("vehicleType", "car_petrol")),
                   journey_option(2, "walk", [walk_leg(start, end)], body.get("vehicleType", "car_petrol"))]
        options[0]["recommended"] = True
        options[1]["recommended"] = False
    else:
        options = plan_local(start, end, body.get("sort", "fastest"), body.get("vehicleType", "car_petrol"))
    return jsonify(isGlobalEstimate=global_estimate, fromStop=start, toStop=end, vehicleRates=VEHICLE_RATES, options=options)


@app.route("/api/geocode", methods=["GET"])
def geocode():
    query = request.args.get("q", "").strip()
    scope, language = request.args.get("scope", "all"), request.args.get("lang", "en")
    if len(query) < 2:
        return jsonify(results=[])
    output = []
    ql = query.casefold()
    if scope in ("local", "all"):
        for stop in stops:
            if any(ql in str(value).casefold() for value in [stop["code"], stop["area"], *stop["name"].values()]):
                output.append({**stop, "source": "transit", "displayName": f"{stop['name']['en']} — {stop['area']} (Bengaluru Transit Stop)"})
                if len(output) >= 8:
                    break
    warning = None
    if scope in ("world", "all"):
        try:
            params = urllib.parse.urlencode({"q": query, "format": "jsonv2", "limit": 8, "accept-language": language})
            results = external_json(f"https://nominatim.openstreetmap.org/search?{params}")
            for item in results:
                name = item.get("display_name", query)
                lat, lng = float(item["lat"]), float(item["lon"])
                output.append({"id": f"world_{lat}_{lng}", "code": "WLD", "name": {"en": name, "hi": name, "kn": name},
                               "type": "world", "area": name, "lat": lat, "lng": lng, "amenities": [],
                               "wheelchairAccessible": False, "source": "world", "displayName": name})
        except Exception as error:
            warning = str(error)
    result = {"query": query, "scope": scope, "results": output}
    if warning:
        result["warning"] = warning
    return jsonify(result)


@app.route("/api/directions", methods=["GET"])
def directions():
    try:
        from_lat, from_lng = float(request.args["fromLat"]), float(request.args["fromLng"])
        to_lat, to_lng = float(request.args["toLat"]), float(request.args["toLng"])
    except (KeyError, ValueError):
        return jsonify(error="Valid coordinates required."), 400
    profile = request.args.get("profile", "driving")
    mode = {"foot": "foot", "walking": "foot", "cycling": "cycling", "driving": "driving"}.get(profile, "driving")
    url = f"https://router.project-osrm.org/route/v1/{mode}/{from_lng},{from_lat};{to_lng},{to_lat}?overview=full&geometries=geojson&steps=true"
    try:
        result = external_json(url, timeout=20)
        route = result["routes"][0]
        coordinates = route["geometry"]["coordinates"]
        steps = []
        for leg in route.get("legs", []):
            for step in leg.get("steps", []):
                maneuver = step.get("maneuver", {})
                instruction = maneuver.get("type", "Continue").replace("_", " ").title()
                if maneuver.get("modifier"):
                    instruction += " " + maneuver["modifier"]
                if step.get("name"):
                    instruction += f" onto {step['name']}"
                steps.append({"instruction": instruction, "distanceMeters": round(step.get("distance", 0))})
        return jsonify(distanceKm=round(route["distance"] / 1000, 2), durationMinutes=max(1, round(route["duration"] / 60)),
                       polyline=[{"lat": lat, "lng": lng} for lng, lat in coordinates], steps=steps, isRoadRouted=True)
    except Exception:
        distance = haversine_km(from_lat, from_lng, to_lat, to_lng)
        return jsonify(distanceKm=distance, durationMinutes=max(1, round(distance * 2.5)),
                       polyline=[{"lat": from_lat, "lng": from_lng}, {"lat": to_lat, "lng": to_lng}],
                       steps=[{"instruction": "Follow the direct route estimate", "distanceMeters": round(distance * 1000)}], isRoadRouted=False)


@app.route("/api/favorites", methods=["POST"])
def add_favorite():
    user = current_user()
    if not user:
        return jsonify(error="Please log in to save favorites."), 401
    body = request.get_json(silent=True) or {}
    exists = next((item for item in user["favorites"] if item.get("fromStopId") == body.get("fromStopId") and item.get("toStopId") == body.get("toStopId")), None)
    if not exists:
        user["favorites"].insert(0, {"id": new_id("fav"), "label": body.get("label") or f"{body.get('fromName')} → {body.get('toName')}",
                                      "fromStopId": body.get("fromStopId"), "toStopId": body.get("toStopId"),
                                      "fromName": body.get("fromName"), "toName": body.get("toName"),
                                      "estimatedFare": body.get("estimatedFare", 0), "estimatedMinutes": body.get("estimatedMinutes", 0)})
    return jsonify(favorites=user["favorites"], user=public_user(user)), 201


@app.route("/api/favorites/<favorite_id>", methods=["DELETE"])
def delete_favorite(favorite_id):
    user = current_user()
    if not user:
        return jsonify(error="Please log in."), 401
    user["favorites"] = [item for item in user["favorites"] if item["id"] != favorite_id]
    return jsonify(favorites=user["favorites"], user=public_user(user))


@app.route("/api/favorites/log-trip", methods=["POST"])
def log_trip():
    user = current_user()
    if not user:
        return jsonify(error="Please log in to log trips."), 401
    body = request.get_json(silent=True) or {}
    user["totalTripsLogged"] += 1
    user["totalMoneySavedInr"] += float(body.get("moneySavedInr", 0) or 0)
    user["totalCo2SavedKg"] += float(body.get("co2SavedKg", 0) or 0)
    return jsonify(user=public_user(user)), 201


def admin_user():
    user = current_user()
    return user if user and user["role"] == "admin" else None


@app.route("/api/admin/overview", methods=["GET"])
def admin_overview():
    if not admin_user():
        return jsonify(error="Admin login required."), 403
    return jsonify(stops=len(stops), routes=len(routes), facilities=len(facilities), alerts=len(alerts))


@app.route("/api/admin/stops", methods=["POST"])
def admin_create_stop():
    if not admin_user():
        return jsonify(error="Admin login required."), 403
    body = request.get_json(silent=True) or {}
    stop_id = new_id("stop")
    name = body.get("name") or {}
    label = name.get("en", "New Stop") if isinstance(name, dict) else str(name)
    stop = {"id": stop_id, "_id": stop_id, "code": str(body.get("code", "NEW")).upper(),
            "name": {"en": label, "hi": (name.get("hi") if isinstance(name, dict) else None) or label,
                     "kn": (name.get("kn") if isinstance(name, dict) else None) or label},
            "type": body.get("type", "bus"), "area": body.get("area", "Bengaluru"),
            "lat": float(body.get("lat") or CITY_CENTER["lat"]), "lng": float(body.get("lng") or CITY_CENTER["lng"]),
            "amenities": ["Shelter"], "wheelchairAccessible": True, "isSampleData": True}
    stops.append(stop)
    return jsonify(stop=stop), 201


@app.route("/api/admin/stops/<stop_id>", methods=["PUT", "DELETE"])
def admin_stop(stop_id):
    if not admin_user():
        return jsonify(error="Admin login required."), 403
    stop = next((item for item in stops if item["id"] == stop_id), None)
    if request.method == "DELETE":
        if stop:
            stops.remove(stop)
        return jsonify(deleted=True)
    if not stop:
        return jsonify(error="Stop not found."), 404
    body = request.get_json(silent=True) or {}
    stop.update({key: value for key, value in body.items() if key in ("code", "type", "area", "lat", "lng", "amenities", "wheelchairAccessible")})
    if "name" in body:
        stop["name"] = body["name"]
    return jsonify(stop=stop)


@app.route("/api/admin/routes/<route_id>", methods=["PUT", "DELETE"])
def admin_route(route_id):
    if not admin_user():
        return jsonify(error="Admin login required."), 403
    route = next((item for item in routes if item["id"] == route_id), None)
    if not route:
        return jsonify(error="Route not found."), 404
    if request.method == "DELETE":
        routes.remove(route)
        return jsonify(deleted=True)
    body = request.get_json(silent=True) or {}
    for key in ("fare", "schedule"):
        if isinstance(body.get(key), dict):
            route[key].update(body[key])
    return jsonify(route=format_route(route))


@app.route("/api/admin/alerts", methods=["POST"])
def admin_create_alert():
    if not admin_user():
        return jsonify(error="Admin login required."), 403
    body = request.get_json(silent=True) or {}
    title, message = body.get("title") or {}, body.get("message") or {}
    title_text = title.get("en", "Alert") if isinstance(title, dict) else str(title)
    message_text = message.get("en", "") if isinstance(message, dict) else str(message)
    alert_id = new_id("alert")
    alert = {"id": alert_id, "_id": alert_id, "title": {"en": title_text, "hi": title_text, "kn": title_text},
             "message": {"en": message_text, "hi": message_text, "kn": message_text}, "severity": body.get("severity", "warning"),
             "mode": body.get("mode", "bus"), "routeCode": str(body.get("routeCode", "")).upper(),
             "delayMinutes": int(body.get("delayMinutes", 0) or 0), "active": True}
    alerts.insert(0, alert)
    return jsonify(alert=alert), 201


@app.route("/api/admin/alerts/<alert_id>", methods=["PUT", "DELETE"])
def admin_alert(alert_id):
    if not admin_user():
        return jsonify(error="Admin login required."), 403
    alert = next((item for item in alerts if item["id"] == alert_id), None)
    if request.method == "DELETE":
        if alert:
            alerts.remove(alert)
        return jsonify(deleted=True)
    if not alert:
        return jsonify(error="Alert not found."), 404
    body = request.get_json(silent=True) or {}
    alert.update(body)
    return jsonify(alert=alert)


@app.route("/api/admin/facilities", methods=["POST"])
def admin_create_facility():
    if not admin_user():
        return jsonify(error="Admin login required."), 403
    body = request.get_json(silent=True) or {}
    facility_id = new_id("fac")
    facility = {"id": facility_id, "_id": facility_id, "type": body.get("type", "bus_stop"),
                "name": body.get("name") or {"en": "New Facility", "hi": "New Facility", "kn": "New Facility"},
                "address": body.get("address", "Bengaluru"), "lat": float(body.get("lat") or CITY_CENTER["lat"]),
                "lng": float(body.get("lng") or CITY_CENTER["lng"]), "openHours": body.get("openHours", "24 hours"),
                "capacity": body.get("capacity", ""), "notes": body.get("notes", ""), "isSampleData": True}
    facilities.append(facility)
    return jsonify(facility=facility), 201


@app.route("/api/admin/facilities/<facility_id>", methods=["PUT", "DELETE"])
def admin_facility(facility_id):
    if not admin_user():
        return jsonify(error="Admin login required."), 403
    facility = next((item for item in facilities if item["id"] == facility_id), None)
    if request.method == "DELETE":
        if facility:
            facilities.remove(facility)
        return jsonify(deleted=True)
    if not facility:
        return jsonify(error="Facility not found."), 404
    facility.update(request.get_json(silent=True) or {})
    return jsonify(facility=facility)


@app.errorhandler(404)
def not_found(_error):
    if request.path.startswith("/api/"):
        return jsonify(error=f"Not found: {request.path}"), 404
    return "Not found", 404


if __name__ == "__main__":
    port = int(os.environ.get("PYTHON_PORT", "8081"))
    print(f"NammaTransit Python app running at http://localhost:{port}")
    app.run(host="127.0.0.1", port=port, debug=False)
