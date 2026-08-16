// Simple client-side weather dashboard using OpenWeatherMap

const apiKey = window.OPENWEATHER_API_KEY || '';
const elements = {
  form: document.getElementById('searchForm'),
  cityInput: document.getElementById('cityInput'),
  geoBtn: document.getElementById('geoBtn'),
  weatherCard: document.getElementById('weatherCard'),
  location: document.getElementById('location'),
  description: document.getElementById('description'),
  temp: document.getElementById('temp'),
  humidity: document.getElementById('humidity'),
  wind: document.getElementById('wind'),
  icon: document.getElementById('icon'),
  error: document.getElementById('error')
};

function showError(msg){
  elements.error.textContent = msg;
  elements.weatherCard.classList.add('hidden');
}

function clearError(){
  elements.error.textContent = '';
}

async function fetchWeatherByCity(city){
  if(!apiKey){
    showError('API key not found. Add config.js with window.OPENWEATHER_API_KEY set. See README.');
    return;
  }
  try{
    clearError();
    const url = `https://api.openweathermap.org/data/2.5/weather?q=${encodeURIComponent(city)}&appid=${apiKey}&units=metric`;
    const res = await fetch(url);
    if(!res.ok){
      const data = await res.json();
      throw new Error(data.message || 'Failed to fetch weather');
    }
    const data = await res.json();
    updateUI(data);
  }catch(err){
    showError(err.message);
  }
}

async function fetchWeatherByCoords(lat, lon){
  if(!apiKey){
    showError('API key not found. Add config.js with window.OPENWEATHER_API_KEY set. See README.');
    return;
  }
  try{
    clearError();
    const url = `https://api.openweathermap.org/data/2.5/weather?lat=${lat}&lon=${lon}&appid=${apiKey}&units=metric`;
    const res = await fetch(url);
    if(!res.ok){
      const data = await res.json();
      throw new Error(data.message || 'Failed to fetch weather');
    }
    const data = await res.json();
    updateUI(data);
  }catch(err){
    showError(err.message);
  }
}

function updateUI(data){
  elements.weatherCard.classList.remove('hidden');
  const name = `${data.name}${data.sys && data.sys.country ? ', ' + data.sys.country : ''}`;
  elements.location.textContent = name;
  elements.description.textContent = data.weather?.[0]?.description || '';
  elements.temp.textContent = `${Math.round(data.main.temp)}°C`;
  elements.humidity.textContent = data.main.humidity;
  elements.wind.textContent = data.wind.speed;
  const icon = data.weather?.[0]?.icon;
  if(icon){
    elements.icon.src = `https://openweathermap.org/img/wn/${icon}@2x.png`;
    elements.icon.alt = data.weather?.[0]?.description || 'weather icon';
  }else{
    elements.icon.src = '';
    elements.icon.alt = '';
  }
}

function init(){
  elements.form.addEventListener('submit', (e)=>{
    e.preventDefault();
    const city = elements.cityInput.value.trim();
    if(city) fetchWeatherByCity(city);
  });

  elements.geoBtn.addEventListener('click', ()=>{
    if(!navigator.geolocation){
      showError('Geolocation is not supported by your browser.');
      return;
    }
    navigator.geolocation.getCurrentPosition((pos)=>{
      fetchWeatherByCoords(pos.coords.latitude, pos.coords.longitude);
    }, (err)=>{
      showError('Unable to retrieve your location.');
    });
  });

  // Optionally try geolocation on load (commented out)
  // navigator.geolocation.getCurrentPosition(p=>fetchWeatherByCoords(p.coords.latitude,p.coords.longitude));
}

window.addEventListener('DOMContentLoaded', init);
