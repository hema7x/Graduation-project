const MAX_FILE_BYTES = 50 * 1024 * 1024
const MAX_SIDE = 1280
// Stronger compression makes the AI less sure of what it sees.
const JPEG_QUALITY = 0.92

export const PHOTO_TYPES = 'image/*,.heic,.heif'

/**
 * Turns any image the browser can open into a small JPEG data URL, the format the API and the AI expect.
 * Throws an error whose message can be shown to the user.
 */
export async function resizePhoto(file, t) {
  if (file.size > MAX_FILE_BYTES) {
    throw new Error(t('The photo is larger than 50 MB. Choose a smaller one.', 'الصورة أكبر من 50 ميجا. اختار صورة أصغر.'))
  }
  try {
    return toJpeg(await openImage(file))
  } catch {
    throw new Error(t('This browser cannot open this file. Choose another photo, or save it as JPG first.',
      'المتصفح مش قادر يفتح الملف ده. اختار صورة تانية، أو احفظها JPG الأول.'))
  }
}

async function openImage(file) {
  const url = URL.createObjectURL(file)
  try {
    const image = new Image()
    image.src = url
    await image.decode()
    return image
  } catch (error) {
    if (!(await isHeic(file))) throw error
    // iPhone photos: only Safari opens them. The decoder is about 3 MB, so it loads only when needed.
    const { heicTo } = await import('heic-to')
    return heicTo({ blob: file, type: 'bitmap' })
  } finally {
    URL.revokeObjectURL(url)
  }
}

/** Reads the type from the file itself, because Windows often reports none for HEIC. */
async function isHeic(file) {
  const header = await file.slice(4, 12).text()
  return /^ftyp(hei|hev|mif1|msf1)/.test(header)
}

function toJpeg(image) {
  const width = image.naturalWidth ?? image.width
  const height = image.naturalHeight ?? image.height
  const scale = Math.min(1, MAX_SIDE / Math.max(width, height))
  const canvas = document.createElement('canvas')
  canvas.width = Math.max(1, Math.round(width * scale))
  canvas.height = Math.max(1, Math.round(height * scale))
  const context = canvas.getContext('2d')
  // JPEG has no transparency: without this, transparent areas turn black.
  context.fillStyle = 'white'
  context.fillRect(0, 0, canvas.width, canvas.height)
  context.drawImage(image, 0, 0, canvas.width, canvas.height)
  return canvas.toDataURL('image/jpeg', JPEG_QUALITY)
}
