import { useEffect, useState, useSyncExternalStore } from 'react'
import { TileLayer, useMap } from 'react-leaflet'
import { useLanguage } from '../context/Language'

const STYLE_URL = 'https://tiles.openfreemap.org/styles/liberty'
const ATTRIBUTION = '&copy; OpenStreetMap contributors, OpenMapTiles, OpenFreeMap'
const OUTSIDE_LABELS = /country|disputed/

// Dark mode colors: the first rule that matches a layer's name is used.
const DARK_COLORS = [
  [/^background/, '#22454f'],
  [/waterway/, '#2f9cc4'],
  [/water/, '#0f5069'],
  [/building/, '#2f4f5c'],
  [/wood|grass|park|pitch|track$|cemetery/, '#24504a'],
  [/sand/, '#3a4a45'],
  [/hospital/, '#4d3f4b'],
  [/school/, '#3f4a4f'],
  [/residential/, '#284450'],
  [/aeroway/, '#35525e'],
  [/casing/, '#14272f'],
  [/motorway/, '#d9964a'],
  [/trunk_primary/, '#c2a252'],
  [/secondary_tertiary/, '#7f9aa4'],
  [/rail/, '#6c848e'],
  [/road|bridge|tunnel/, '#58747f'],
  [/boundary/, '#5b8590'],
]

function applyDarkColors(layer) {
  const { type } = layer
  if (type === 'symbol') {
    layer.paint = { ...layer.paint, 'text-color': '#eaf4f5', 'text-halo-color': '#14262e', 'text-halo-width': 1.4, 'text-halo-blur': 0 }
  } else if (type === 'raster') {
    layer.paint = { ...layer.paint, 'raster-brightness-max': 0.35, 'raster-saturation': -0.6, 'raster-opacity': 0.15 }
  } else if (!layer.paint?.['fill-pattern']) {
    const color = DARK_COLORS.find(([name]) => name.test(layer.id))?.[1]
    if (color) layer.paint = { ...layer.paint, [`${type}-color`]: color }
  }
}

function watchTheme(onChange) {
  const observer = new MutationObserver(onChange)
  observer.observe(document.documentElement, { attributes: true, attributeFilter: ['data-theme'] })
  return () => observer.disconnect()
}
const isDark = () => document.documentElement.dataset.theme === 'dark'

async function loadStyle(dark, lang) {
  const res = await fetch(STYLE_URL)
  if (!res.ok) throw new Error('The map style is not available')
  const style = await res.json()

  // Place names follow the language of the site.
  const label = ['coalesce', ['get', `name:${lang}`], ['get', 'name']]
  style.layers = style.layers.filter((layer) => !OUTSIDE_LABELS.test(layer.id))
  for (const layer of style.layers) {
    if (JSON.stringify(layer.layout?.['text-field'] ?? '').includes('name')) layer.layout['text-field'] = label
    // City names go under their dot, so the coast does not cut the northern ones.
    if (layer.id.startsWith('label_city')) Object.assign(layer.layout, { 'text-anchor': 'top', 'text-offset': [0, 0.3] })
    if (dark) applyDarkColors(layer)
  }
  return style
}

// The map library is large, so it is downloaded only when a map is opened.
async function loadMapLibrary() {
  const [{ default: maplibre }, { maplibreGL }, { default: rtlUrl }] = await Promise.all([
    import('maplibre-gl'),
    import('@maplibre/maplibre-gl-leaflet'),
    import('../../node_modules/@mapbox/mapbox-gl-rtl-text/dist/mapbox-gl-rtl-text.js?url'),
    import('maplibre-gl/dist/maplibre-gl.css'),
  ])
  // Joins the Arabic letters and writes them from right to left.
  if (maplibre.getRTLTextPluginStatus() === 'unavailable')
    maplibre.setRTLTextPlugin(new URL(rtlUrl, window.location.href).href, false).catch(() => {})
  return maplibreGL
}

export default function BaseMap() {
  const map = useMap()
  const { lang } = useLanguage()
  const dark = useSyncExternalStore(watchTheme, isDark)
  const [failed, setFailed] = useState(false)

  useEffect(() => {
    let layer
    let closed = false
    Promise.all([loadMapLibrary(), loadStyle(dark, lang)])
      .then(([createLayer, style]) => {
        if (closed) return
        layer = createLayer({ style, attributionControl: { customAttribution: ATTRIBUTION } })
        layer.addTo(map)
      })
      .catch(() => { if (!closed) setFailed(true) })

    return () => {
      closed = true
      if (layer && map.hasLayer(layer)) layer.remove()
    }
  }, [map, dark, lang])

  // Plain picture tiles, for browsers that cannot draw the modern map.
  if (!failed) return null
  return (
    <TileLayer url="https://tile.openstreetmap.org/{z}/{x}/{y}.png" attribution="&copy; OpenStreetMap contributors" />
  )
}
