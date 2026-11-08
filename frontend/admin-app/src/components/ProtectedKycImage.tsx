import { FileProtectOutlined, ReloadOutlined, WarningOutlined } from '@ant-design/icons'
import { Button, Image, Skeleton, Typography } from 'antd'
import { useEffect, useState } from 'react'
import { apiClient } from '../api/client'
import { resolveMediaUrl } from '../api/resolveUrl'
import { useAuth } from '../auth/AuthContext'

export interface ProtectedKycImageProps {
  url?: string | null
  alt: string
  width?: number | string
  height?: number | string
}

/**
 * Loads protected KYC images (`/uploads/driver/nic_front/...` and `/uploads/driver/nic_back/...`)
 * using the authenticated Axios client (`Authorization: Bearer <idToken>`) and renders an
 * Ant Design `<Image>` with full preview modal support and automatic `URL.revokeObjectURL` cleanup.
 */
export function ProtectedKycImage({
  url,
  alt,
  width = 240,
  height = 156,
}: Readonly<ProtectedKycImageProps>) {
  const { idToken } = useAuth()
  const resolvedUrl = resolveMediaUrl(url)
  const [objectUrl, setObjectUrl] = useState<string | null>(null)
  const [loading, setLoading] = useState<boolean>(false)
  const [errorMsg, setErrorMsg] = useState<string | null>(null)
  const [reloadNonce, setReloadNonce] = useState<number>(0)

  useEffect(() => {
    if (!resolvedUrl) {
      setObjectUrl(null)
      setErrorMsg(null)
      setLoading(false)
      return
    }

    let isMounted = true
    let createdObjectUrl: string | null = null
    const abortController = new AbortController()

    setLoading(true)
    setErrorMsg(null)

    apiClient(idToken)
      .get<Blob>(resolvedUrl, {
        responseType: 'blob',
        signal: abortController.signal,
      })
      .then((res) => {
        if (!isMounted) return
        createdObjectUrl = URL.createObjectURL(res.data)
        setObjectUrl(createdObjectUrl)
        setLoading(false)
      })
      .catch((err) => {
        if (!isMounted || abortController.signal.aborted) return
        const status = err?.response?.status
        if (status === 404) {
          setErrorMsg('Document file not found on server')
        } else if (status === 401 || status === 403) {
          setErrorMsg('Access denied to KYC document')
        } else {
          setErrorMsg('Unable to load KYC scan')
        }
        setObjectUrl(null)
        setLoading(false)
      })

    return () => {
      isMounted = false
      abortController.abort()
      if (createdObjectUrl) {
        URL.revokeObjectURL(createdObjectUrl)
      }
    }
  }, [resolvedUrl, idToken, reloadNonce])

  if (!resolvedUrl) {
    return (
      <div
        style={{
          width,
          height,
          borderRadius: 10,
          border: '1px dashed var(--color-border)',
          background: 'var(--color-bg-layout)',
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          justifyContent: 'center',
          gap: 6,
          padding: 12,
          textAlign: 'center',
        }}
      >
        <FileProtectOutlined style={{ fontSize: 22, color: 'var(--color-text-muted)' }} />
        <Typography.Text type="secondary" style={{ fontSize: 12 }}>
          {alt}: Not uploaded
        </Typography.Text>
      </div>
    )
  }

  if (loading) {
    return (
      <div style={{ width, height, borderRadius: 10, overflow: 'hidden' }}>
        <Skeleton.Image active style={{ width: '100%', height: '100%' }} />
      </div>
    )
  }

  if (errorMsg || !objectUrl) {
    return (
      <div
        style={{
          width,
          height,
          borderRadius: 10,
          border: '1px solid var(--color-border)',
          background: 'var(--color-bg-layout)',
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          justifyContent: 'center',
          gap: 6,
          padding: 12,
          textAlign: 'center',
        }}
      >
        <WarningOutlined style={{ fontSize: 20, color: '#d97706' }} />
        <Typography.Text style={{ fontSize: 12, fontWeight: 600 }}>{alt}</Typography.Text>
        <Typography.Text type="secondary" style={{ fontSize: 11 }}>
          {errorMsg ?? 'Unavailable'}
        </Typography.Text>
        <Button
          size="small"
          icon={<ReloadOutlined />}
          onClick={() => setReloadNonce((n) => n + 1)}
        >
          Retry
        </Button>
      </div>
    )
  }

  return (
    <div
      style={{
        display: 'inline-flex',
        flexDirection: 'column',
        gap: 6,
        border: '1px solid var(--color-border)',
        borderRadius: 10,
        padding: 8,
        background: 'var(--color-bg-container)',
      }}
    >
      <Image
        width={width}
        height={height}
        src={objectUrl}
        alt={alt}
        style={{ borderRadius: 6, objectFit: 'cover' }}
      />
      <Typography.Text
        type="secondary"
        style={{ fontSize: 12, fontWeight: 500, textAlign: 'center' }}
      >
        {alt} (Protected KYC)
      </Typography.Text>
    </div>
  )
}
