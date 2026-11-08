import { env } from '../auth/env'

function getApiOrigin(): string {
  const base = env.apiBaseUrl.trim()
  if (!base) return ''
  try {
    const parsed = new URL(base)
    return parsed.origin
  } catch {
    return base.replace(/\/api\/?$/i, '').replace(/\/+$/, '')
  }
}

/**
 * Resolves media/upload URLs safely against the active API origin.
 * - Converts relative `/uploads/...` paths to `${apiOrigin}/uploads/...`
 * - Rewrites legacy `http://localhost:...` or `http://<host>/uploads/...` URLs
 *   to the active API origin so Cloudflare HTTPS pages never suffer Mixed Content blocks.
 */
export function resolveMediaUrl(url?: string | null): string | undefined {
  if (!url) return undefined
  const value = url.trim()
  if (!value) return undefined

  if (value.startsWith('data:') || value.startsWith('blob:')) {
    return value
  }

  const apiOrigin = getApiOrigin()

  if (value.startsWith('http://') || value.startsWith('https://')) {
    if (!apiOrigin) return value
    try {
      const parsed = new URL(value)
      const activeOriginUrl = new URL(apiOrigin)
      const isUploadPath = parsed.pathname.toLowerCase().startsWith('/uploads/')
      const isLocalLoopback =
        parsed.hostname === 'localhost' ||
        parsed.hostname === '127.0.0.1' ||
        parsed.hostname === '10.0.2.2'
      const isSameHostInsecure =
        parsed.hostname.toLowerCase() === activeOriginUrl.hostname.toLowerCase() &&
        parsed.protocol === 'http:' &&
        activeOriginUrl.protocol === 'https:'

      if (isUploadPath || isLocalLoopback || isSameHostInsecure) {
        return `${apiOrigin}${parsed.pathname}${parsed.search}`
      }
      return value
    } catch {
      return value
    }
  }

  if (!apiOrigin) return value
  const normalizedPath = value.startsWith('/') ? value : `/${value}`
  return `${apiOrigin}${normalizedPath}`
}
