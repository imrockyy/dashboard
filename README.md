# Weather Dashboard

This is a simple static weather dashboard that fetches current weather data from OpenWeatherMap and displays it in a clean UI.

Features
- Search weather by city name
- Use browser geolocation to get current location weather
- Shows temperature, description, humidity, wind speed, and icon

Setup
1. Get a (free) API key from OpenWeatherMap: https://openweathermap.org/api
2. Create a file named `config.js` in the repo root with this content:

```js
// config.js (DO NOT COMMIT)
window.OPENWEATHER_API_KEY = 'YOUR_API_KEY_HERE';
```

You can copy `config.example.js` and replace the placeholder.

Run locally
- Open `index.html` in a browser (for geolocation and fetch to work reliably, serve via a local static server):
  - Python: `python -m http.server 8000`
  - Node: `npx serve .`
  Then open http://localhost:8000

Notes
- This app requests weather directly from OpenWeatherMap from the client; if you want to keep the API key secret, add a small server-side proxy instead.

