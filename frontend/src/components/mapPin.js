import L from 'leaflet'

const PULSE = '<span class="map-pin-pulse"></span>'

export const createPin = (color, { pulse = false } = {}) => L.divIcon({
  className: 'map-pin',
  html: `${pulse ? PULSE : ''}<svg viewBox="0 0 32 44" width="36" height="50" aria-hidden="true">
    <path d="M16 1C7.7 1 1 7.7 1 16c0 11 15 27 15 27s15-16 15-27C31 7.7 24.3 1 16 1z" fill="${color}" stroke="#fff" stroke-width="2"/>
    <circle cx="16" cy="16" r="6" fill="#fff"/>
  </svg>`,
  iconSize: [36, 50],
  iconAnchor: [18, 49],
  popupAnchor: [0, -46],
})
