import { useEffect, useRef, useState } from 'react'
import L from 'leaflet'
import { Maximize2 } from 'lucide-react'
import { AttributionControl, MapContainer, Marker, Polygon, Popup, ScaleControl, useMap, useMapEvents } from 'react-leaflet'
import 'leaflet/dist/leaflet.css'
import { api } from '../api/client'
import { useLanguage } from '../context/Language'
import BaseMap from './BaseMap'
import egyptBorder from './egyptBorder.json'
import { createPin } from './mapPin'

const EGYPT_BOUNDS = L.latLngBounds(egyptBorder.flat())
const PLACE_ZOOM = 16
const ZOOM_SECONDS = 2
const RED_SEA = [25.9, 36.1]
const WORLD = [[-90, -180], [-90, 180], [90, 180], [90, -180]]

const pinIcon = createPin('#dc2626', { pulse: true })

const seaLabel = (name) => L.divIcon({ className: 'map-sea-label', html: `<span>${name}</span>`, iconSize: [0, 0] })

function isInside(border, lat, lng) {
  let inside = false
  border.forEach(([lat1, lng1], i) => {
    const [lat2, lng2] = border[(i + 1) % border.length]
    if ((lat1 > lat) !== (lat2 > lat) && lng < ((lng2 - lng1) * (lat - lat1)) / (lat2 - lat1) + lng1) inside = !inside
  })
  return inside
}

const isInEgypt = (lat, lng) => egyptBorder.some((border) => isInside(border, lat, lng))

const zoomOptions = () => ({
  animate: !window.matchMedia('(prefers-reduced-motion: reduce)').matches,
  duration: ZOOM_SECONDS,
})

function MapController({ view, position, onPick }) {
  const map = useMap()
  const pressedAt = useRef(null)
  useMapEvents({
    mousedown: (e) => { pressedAt.current = e.containerPoint },
    click: (e) => {
      // Trying to drag the map must not pick a place.
      const dragged = pressedAt.current?.distanceTo(e.containerPoint) > 6
      if (!dragged) onPick(e.latlng)
    },
  })

  // The map cannot be zoomed out further than the whole of Egypt, whatever the size of the box.
  useEffect(() => {
    const limitZoom = () => {
      map.setMinZoom(0) // the old limit would change the calculation
      map.setMinZoom(map.getBoundsZoom(EGYPT_BOUNDS))
    }
    const fitEgypt = () => {
      const showsAllEgypt = map.getZoom() <= map.getMinZoom() + 0.01
      limitZoom()
      if (showsAllEgypt) map.fitBounds(EGYPT_BOUNDS, { animate: false })
    }
    limitZoom()
    map.on('resize', fitEgypt)
    return () => map.off('resize', fitEgypt)
  }, [map])

  // The map of all Egypt stays still. It can be moved only after zooming in on a place.
  useEffect(() => {
    const lockWholeMap = () => {
      const action = map.getZoom() > map.getMinZoom() + 0.01 ? 'enable' : 'disable'
      for (const control of [map.dragging, map.touchZoom, map.keyboard]) control?.[action]()
    }
    lockWholeMap()
    map.on('zoomend zoomlevelschange', lockWholeMap)
    return () => map.off('zoomend zoomlevelschange', lockWholeMap)
  }, [map])

  useEffect(() => {
    if (view) map.flyTo(view.center, view.zoom, zoomOptions())
  }, [map, view])

  // Shows the chosen place up close, and keeps the zoom if the user is already closer.
  useEffect(() => {
    if (position) map.flyTo(position, Math.max(map.getZoom(), PLACE_ZOOM), zoomOptions())
  }, [map, position])

  return null
}

// Without this, a click on the button also picks the place under it.
const ignoreMapClicks = (button) => { if (button) L.DomEvent.disableClickPropagation(button) }

function ShowEgyptButton({ label }) {
  const map = useMap()
  const [zoomedIn, setZoomedIn] = useState(false)
  useMapEvents({ zoomend: () => setZoomedIn(map.getZoom() > map.getMinZoom() + 0.5) })

  if (!zoomedIn) return null
  return (
    <div className="leaflet-top leaflet-right">
      <button
        type="button"
        className="map-show-egypt leaflet-control"
        ref={ignoreMapClicks}
        onClick={() => map.flyToBounds(EGYPT_BOUNDS, zoomOptions())}
      >
        <Maximize2 size={14} aria-hidden="true" /> {label}
      </button>
    </div>
  )
}

export default function LocationMap({ position, onPick }) {
  const { t, lang } = useLanguage()
  const [query, setQuery] = useState('')
  const [results, setResults] = useState([])
  const [governorates, setGovernorates] = useState([])
  const [view, setView] = useState(null)
  const [message, setMessage] = useState('')

  useEffect(() => {
    api('/governorates').then(setGovernorates).catch(() => {})
  }, [])

  async function findPlaces(text) {
    const res = await fetch(
      `https://nominatim.openstreetmap.org/search?format=json&countrycodes=eg&limit=5&accept-language=${lang}&q=${encodeURIComponent(text)}`,
    )
    if (!res.ok) throw new Error()
    return res.json()
  }

  function pick({ lat, lng }) {
    if (!isInEgypt(lat, lng)) return setMessage(t('Choose a place inside Egypt', 'اختاري مكان جوه مصر'))
    setMessage('')
    onPick({ lat, lng })
  }

  function selectPoint(lat, lng) {
    setResults([])
    pick({ lat, lng })
  }

  async function search() {
    const text = query.trim()
    if (!text) return
    setMessage('')

    const coords = text.match(/^(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$/)
    if (coords) return selectPoint(Number(coords[1]), Number(coords[2]))

    try {
      const places = await findPlaces(text)
      setResults(places)
      if (places.length === 0) setMessage(t('No results', 'مفيش نتائج'))
    } catch {
      setMessage(t('Search failed', 'البحث فشل'))
    }
  }

  async function goToGovernorate(name) {
    if (!name) return
    setMessage('')
    try {
      const [place] = await findPlaces(`${name} Governorate`)
      if (place) setView({ center: [Number(place.lat), Number(place.lon)], zoom: 10 })
      else setMessage(t('No results', 'مفيش نتائج'))
    } catch {
      setMessage(t('Search failed', 'البحث فشل'))
    }
  }

  return (
    <div className="space-y-3">
      <div className="flex gap-2">
        <input
          className="input"
          value={query}
          onChange={(e) => setQuery(e.target.value)}
          onKeyDown={(e) => e.key === 'Enter' && search()}
          placeholder={t('Search a place or lat, lng', 'ابحثي عن مكان أو إحداثيات')}
        />
        <button type="button" onClick={search} className="mt-1 cursor-pointer rounded-xl bg-brand px-5 text-white">
          {t('Search', 'بحث')}
        </button>
      </div>

      {results.length > 0 && (
        <ul className="divide-y divide-slate-100 rounded-xl border border-slate-200 text-sm">
          {results.map((place) => (
            <li key={place.place_id}>
              <button
                type="button"
                onClick={() => selectPoint(Number(place.lat), Number(place.lon))}
                className="w-full cursor-pointer p-3 text-start hover:bg-teal-50"
              >
                {place.display_name}
              </button>
            </li>
          ))}
        </ul>
      )}

      <select className="input" defaultValue="" onChange={(e) => goToGovernorate(e.target.value)}>
        <option value="">{t('Go to governorate', 'روحي لمحافظة')}</option>
        {governorates.map((g) => (
          <option key={g.id} value={g.nameEn}>{t(g.nameEn, g.nameAr)}</option>
        ))}
      </select>

      {/* Always takes one line, so a message does not move the map under the pointer. */}
      <p role="alert" className="min-h-5 text-sm text-red-600">{message}</p>

      <div dir="ltr" className="report-map relative z-0 overflow-hidden rounded-2xl border border-slate-200">
        <MapContainer bounds={EGYPT_BOUNDS} maxBounds={EGYPT_BOUNDS.pad(0.05)} maxBoundsViscosity={1} zoomSnap={0} scrollWheelZoom={false} doubleClickZoom={false} boxZoom={false} attributionControl={false} className="egypt-map">
          <BaseMap />
          <Polygon positions={[WORLD, ...egyptBorder]} interactive={false} className="map-outside-egypt" />
          <Marker key={lang} position={RED_SEA} icon={seaLabel(t('Red Sea', 'البحر الأحمر'))} interactive={false} keyboard={false} />
          <AttributionControl prefix={false} />
          <ScaleControl imperial={false} />
          <ShowEgyptButton label={t('All Egypt', 'كل مصر')} />
          <MapController view={view} position={position} onPick={pick} />
          {position && (
            <Marker key={`${position.lat},${position.lng}`} position={position} icon={pinIcon}>
              <Popup>{position.lat.toFixed(5)}, {position.lng.toFixed(5)}</Popup>
            </Marker>
          )}
        </MapContainer>
      </div>

      {position && (
        <p className="text-sm font-semibold">
          {t('Coordinates', 'الإحداثيات')}: <span dir="ltr">{position.lat.toFixed(5)}, {position.lng.toFixed(5)}</span>
        </p>
      )}
    </div>
  )
}