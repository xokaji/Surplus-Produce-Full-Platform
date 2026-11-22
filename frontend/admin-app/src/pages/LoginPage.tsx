import { App as AntdApp, Button, Checkbox, Form, Input, Typography } from 'antd'
import type { ValidateErrorEntity } from 'rc-field-form/lib/interface'
import type { KeyboardEvent, ReactNode } from 'react'
import { useCallback, useEffect, useState } from 'react'
import { Navigate, useNavigate } from 'react-router-dom'
import {
  ArrowRightOutlined,
  LockOutlined,
  LogoutOutlined,
  MailOutlined,
  SafetyCertificateOutlined,
  WarningOutlined,
} from '@ant-design/icons'
import { AdminAccessRequiredError, useAuth } from '../auth/AuthContext'
import surplifyLogo from '../assets/logo.png'
import organicProduceHero from '../assets/organic_produce_login.png'

const REMEMBER_EMAIL_KEY = 'surplify.admin.remembered_email'
const LOGIN_TOAST_KEY = 'admin-login-toast'
const STRICT_EMAIL_REGEX = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/

interface FormattedAuthError {
  title: string
  description: string
}

function looksLikeHtml(value: string): boolean {
  const lower = value.trim().toLowerCase()
  return (
    lower.startsWith('<!doctype') ||
    lower.startsWith('<html') ||
    lower.includes('<head>') ||
    lower.includes('cloudflare')
  )
}

function formatAdminLoginError(error: unknown): FormattedAuthError {
  if (!error) {
    return {
      title: 'Authentication Failed',
      description: 'Check your email and password and try again.',
    }
  }

  const err = error as {
    code?: string
    message?: string
    response?: { status?: number; data?: unknown }
  }

  const code = (err.code ?? '').toLowerCase()
  const rawMsg = typeof err.message === 'string' ? err.message : String(error)
  const lowerMsg = rawMsg.toLowerCase()

  if (
    code.includes('invalid-credential') ||
    lowerMsg.includes('invalid-credential') ||
    code.includes('invalid-login-credentials') ||
    lowerMsg.includes('invalid-login-credentials') ||
    code.includes('wrong-password') ||
    lowerMsg.includes('wrong-password')
  ) {
    return {
      title: 'Incorrect Email or Password',
      description: 'Verify your credentials and try again.',
    }
  }
  if (code.includes('missing-password') || lowerMsg.includes('missing-password')) {
    return {
      title: 'Password Required',
      description: 'Enter your administrator password to continue.',
    }
  }
  if (code.includes('user-not-found') || lowerMsg.includes('user-not-found')) {
    return {
      title: 'Account Not Found',
      description: 'No admin account exists for this email address.',
    }
  }
  if (code.includes('invalid-email') || lowerMsg.includes('invalid-email')) {
    return {
      title: 'Invalid Email Format',
      description: 'Enter a valid email address (e.g. admin@surplify.com).',
    }
  }
  if (code.includes('user-disabled') || lowerMsg.includes('user-disabled')) {
    return {
      title: 'Account Disabled',
      description: 'This administrator account has been deactivated.',
    }
  }
  if (
    code.includes('too-many-requests') ||
    lowerMsg.includes('too-many-requests')
  ) {
    return {
      title: 'Too Many Attempts',
      description: 'Wait a few minutes before trying again.',
    }
  }
  if (
    code.includes('network-request-failed') ||
    lowerMsg.includes('network-request-failed')
  ) {
    return {
      title: 'Network Error',
      description: 'Check your internet connection and try again.',
    }
  }
  if (
    code.includes('operation-not-allowed') ||
    lowerMsg.includes('operation-not-allowed')
  ) {
    return {
      title: 'Sign-In Disabled',
      description: 'Email/password authentication is currently disabled.',
    }
  }
  if (code.includes('internal-error') || lowerMsg.includes('internal-error')) {
    return {
      title: 'Authentication Service Error',
      description: 'Unable to complete sign-in right now. Try again shortly.',
    }
  }

  const status = err.response?.status
  if (status === 401) {
    return {
      title: 'Session Expired',
      description: 'Please sign in again.',
    }
  }
  if (status === 403) {
    return {
      title: 'Access Denied',
      description: 'Administrator privileges are required.',
    }
  }
  if (status === 404) {
    return {
      title: 'Admin Profile Missing',
      description: 'No admin record found for this account.',
    }
  }
  if (status === 429) {
    return {
      title: 'Rate Limit Reached',
      description: 'Wait a moment and try again.',
    }
  }
  if (status && status >= 500) {
    return {
      title: 'Server Unavailable',
      description: 'Service is temporarily unavailable. Try again shortly.',
    }
  }

  if (
    lowerMsg.includes('network error') ||
    lowerMsg.includes('timeout') ||
    lowerMsg.includes('failed to fetch')
  ) {
    return {
      title: 'Connection Offline',
      description: 'Unable to reach the server. Check your connection.',
    }
  }

  if (
    rawMsg &&
    !rawMsg.includes('Firebase:') &&
    !rawMsg.includes('AxiosError') &&
    !looksLikeHtml(rawMsg) &&
    rawMsg.length <= 140
  ) {
    return {
      title: 'Sign-In Error',
      description: rawMsg,
    }
  }

  return {
    title: 'Authentication Failed',
    description: 'Unable to sign in. Verify your credentials and try again.',
  }
}

function getRememberedEmail(): string {
  try {
    return globalThis.localStorage?.getItem(REMEMBER_EMAIL_KEY)?.trim() ?? ''
  } catch {
    return ''
  }
}

export function LoginPage() {
  const navigate = useNavigate()
  const { notification } = AntdApp.useApp()
  const [form] = Form.useForm<{ email: string; password: string }>()
  const { user, isAdmin, role, signIn, signOut, loading } = useAuth()
  const [capsLockOn, setCapsLockOn] = useState<boolean>(false)
  const [rememberEmail, setRememberEmail] = useState<boolean>(true)

  const showToast = useCallback(
    (
      type: 'error' | 'warning' | 'success',
      title: string,
      description: string,
      btn?: ReactNode,
    ) => {
      const accentColor =
        type === 'error'
          ? '#dc2626'
          : type === 'warning'
            ? '#d97706'
            : '#16a34a'

      notification[type]({
        key: LOGIN_TOAST_KEY,
        message: title,
        description,
        placement: 'bottomRight',
        duration: type === 'success' ? 2.4 : 4.5,
        btn,
        style: {
          borderRadius: 12,
          borderLeft: `4px solid ${accentColor}`,
          boxShadow: '0 14px 32px rgba(15, 23, 42, 0.16)',
        },
      })
    },
    [notification],
  )

  const handleSwitchAccount = useCallback(async () => {
    notification.destroy(LOGIN_TOAST_KEY)
    await signOut()
    showToast(
      'success',
      'Signed Out',
      'Sign in with an authorized administrator account.',
    )
  }, [notification, showToast, signOut])

  const showNonAdminToast = useCallback(
    (accountEmail?: string | null) => {
      showToast(
        'error',
        'Admin Access Required',
        `${accountEmail ?? 'This account'} does not have administrator privileges.`,
        <Button
          size="small"
          danger
          icon={<LogoutOutlined />}
          onClick={() => void handleSwitchAccount()}
        >
          Switch Account
        </Button>,
      )
    },
    [handleSwitchAccount, showToast],
  )

  useEffect(() => {
    const saved = getRememberedEmail()
    if (saved) {
      form.setFieldsValue({ email: saved })
    }
  }, [form])

  const isSignedInNonAdmin = Boolean(!loading && user && role !== 'Admin')

  useEffect(() => {
    if (isSignedInNonAdmin) {
      showNonAdminToast(user?.email)
    }
  }, [isSignedInNonAdmin, showNonAdminToast, user?.email])

  if (!loading && user && isAdmin) {
    return <Navigate to="/" replace />
  }

  const handlePasswordKeyEvent = (e: KeyboardEvent<HTMLInputElement>) => {
    if (typeof e.getModifierState === 'function') {
      setCapsLockOn(e.getModifierState('CapsLock'))
    }
  }

  const onFinishFailed = (
    errorInfo: ValidateErrorEntity<{ email: string; password: string }>,
  ) => {
    const firstError =
      errorInfo.errorFields?.[0]?.errors?.[0] ??
      'Please enter a valid email and password.'
    showToast('warning', 'Check Your Credentials', firstError)
  }

  const onFinish = async (values: { email: string; password: string }) => {
    const email = values.email.trim()
    const password = values.password

    if (!STRICT_EMAIL_REGEX.test(email)) {
      showToast(
        'warning',
        'Invalid Email Format',
        'Enter a valid email address (e.g. admin@surplify.com).',
      )
      return
    }

    if (password.trim().length === 0) {
      showToast(
        'warning',
        'Invalid Password',
        'Password cannot consist only of blank spaces.',
      )
      return
    }

    if (typeof navigator !== 'undefined' && navigator.onLine === false) {
      showToast(
        'error',
        'Connection Offline',
        'You appear to be offline. Reconnect and try again.',
      )
      return
    }

    notification.destroy(LOGIN_TOAST_KEY)

    try {
      if (rememberEmail && email) {
        globalThis.localStorage?.setItem(REMEMBER_EMAIL_KEY, email)
      } else {
        globalThis.localStorage?.removeItem(REMEMBER_EMAIL_KEY)
      }
    } catch {
      // Ignore storage access errors
    }

    try {
      await signIn(email, password)
      showToast(
        'success',
        'Welcome Back',
        'Signed in to Surplify Admin Console.',
      )
      navigate('/', { replace: true })
    } catch (e: unknown) {
      if (e instanceof AdminAccessRequiredError) {
        showNonAdminToast(email)
        return
      }
      const formatted = formatAdminLoginError(e)
      showToast('error', formatted.title, formatted.description)
    }
  }

  return (
    <div className="admin-login-viewport">
      <style>{`
        .admin-login-viewport {
          min-height: 100vh;
          display: flex;
          align-items: center;
          justify-content: center;
          padding: 28px 20px;
          background:
            radial-gradient(circle at 15% 15%, rgba(22, 101, 52, 0.08), transparent 36%),
            radial-gradient(circle at 85% 85%, rgba(15, 118, 110, 0.07), transparent 36%),
            linear-gradient(180deg, #f3f7f4 0%, #eaf1ec 100%);
          font-family: 'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;
        }

        .admin-login-shell {
          width: 100%;
          max-width: 980px;
          min-height: 600px;
          display: grid;
          grid-template-columns: 1.05fr 0.95fr;
          border-radius: 24px;
          overflow: hidden;
          background: #ffffff;
          border: 1px solid rgba(203, 213, 225, 0.85);
          box-shadow:
            0 28px 64px -20px rgba(15, 23, 42, 0.16),
            0 8px 24px -8px rgba(20, 83, 45, 0.09);
        }

        /* ── Left Visual Hero (Unobstructed Photography) ──────────── */
        .admin-hero-panel {
          position: relative;
          padding: 36px;
          display: flex;
          flex-direction: column;
          justify-content: space-between;
          color: #ffffff;
          background-color: #0b2918;
          background-image:
            linear-gradient(
              180deg,
              rgba(11, 41, 24, 0.24) 0%,
              rgba(11, 41, 24, 0.42) 52%,
              rgba(11, 41, 24, 0.92) 100%
            ),
            url(${organicProduceHero});
          background-size: cover;
          background-position: center;
          overflow: hidden;
        }

        .hero-status-pill {
          display: inline-flex;
          align-items: center;
          gap: 8px;
          width: fit-content;
          padding: 7px 14px;
          border-radius: 999px;
          background: rgba(15, 23, 42, 0.36);
          border: 1px solid rgba(255, 255, 255, 0.22);
          backdrop-filter: blur(10px);
          color: #f8fafc;
          font-size: 12px;
          font-weight: 600;
          letter-spacing: 0.01em;
        }

        .hero-live-dot {
          width: 8px;
          height: 8px;
          border-radius: 50%;
          background: #4ade80;
          box-shadow: 0 0 0 3px rgba(74, 222, 128, 0.22);
        }

        .hero-bottom-copy {
          position: relative;
          z-index: 1;
        }

        .hero-display-title {
          margin: 0 0 10px;
          font-family: 'Outfit', 'Inter', sans-serif;
          font-size: 34px;
          font-weight: 700;
          line-height: 1.14;
          letter-spacing: -0.03em;
          color: #ffffff;
        }

        .hero-caption {
          margin: 0 0 18px;
          font-size: 14px;
          font-weight: 400;
          color: rgba(241, 245, 249, 0.88);
        }

        .hero-chip-row {
          display: flex;
          flex-wrap: wrap;
          gap: 8px;
        }

        .hero-chip {
          padding: 5px 11px;
          border-radius: 8px;
          background: rgba(255, 255, 255, 0.14);
          border: 1px solid rgba(255, 255, 255, 0.18);
          backdrop-filter: blur(8px);
          color: #ecfdf5;
          font-size: 11.5px;
          font-weight: 600;
        }

        /* ── Right Clean Authentication Workbench ─────────────────── */
        .admin-form-panel {
          padding: 46px 48px 34px;
          display: flex;
          flex-direction: column;
          justify-content: space-between;
          background: #ffffff;
        }

        .brand-header {
          display: flex;
          align-items: center;
          justify-content: space-between;
          gap: 12px;
          margin-bottom: 34px;
        }

        .brand-crop-box {
          width: 158px;
          height: 42px;
          overflow: hidden;
          display: flex;
          align-items: center;
          justify-content: flex-start;
        }

        .brand-crop-box img {
          width: 158px;
          height: 104px;
          object-fit: cover;
          object-position: center;
          mix-blend-mode: multiply;
          display: block;
        }

        .role-pill {
          display: inline-flex;
          align-items: center;
          gap: 6px;
          padding: 4px 11px;
          border-radius: 999px;
          background: #eaf6ee;
          border: 1px solid #bbf7d0;
          color: #166534;
          font-size: 11.5px;
          font-weight: 700;
        }

        .form-heading {
          margin: 0 0 6px !important;
          font-family: 'Outfit', 'Inter', sans-serif !important;
          font-size: 28px !important;
          font-weight: 700 !important;
          letter-spacing: -0.03em;
          color: #0f172a !important;
        }

        .form-subtitle {
          display: block;
          font-size: 14px;
          color: #64748b;
          margin-bottom: 26px;
        }

        .field-label-row {
          width: 100%;
          display: flex;
          align-items: center;
          justify-content: space-between;
        }

        .caps-lock-badge {
          display: inline-flex;
          align-items: center;
          gap: 5px;
          padding: 2px 8px;
          border-radius: 6px;
          background: #fffbeb;
          border: 1px solid #fde68a;
          color: #b45309;
          font-size: 11px;
          font-weight: 700;
        }

        .field-input .ant-input,
        .field-input .ant-input-affix-wrapper {
          border-radius: 11px !important;
          padding: 10px 14px !important;
          background: #f8fafc !important;
          border-color: #cbd5e1 !important;
          transition: border-color 0.15s ease, box-shadow 0.15s ease, background 0.15s ease;
        }

        .field-input .ant-input-affix-wrapper:hover,
        .field-input .ant-input:hover {
          border-color: #15803d !important;
          background: #ffffff !important;
        }

        .field-input .ant-input-affix-wrapper-focused,
        .field-input .ant-input:focus {
          border-color: #166534 !important;
          background: #ffffff !important;
          box-shadow: 0 0 0 3px rgba(22, 101, 52, 0.11) !important;
        }

        .field-input input {
          color: #0f172a !important;
          -webkit-text-fill-color: #0f172a !important;
          caret-color: #166534;
          font-size: 14px;
          font-family: 'Inter', sans-serif;
        }

        .field-input input::placeholder {
          color: #94a3b8 !important;
          -webkit-text-fill-color: #94a3b8 !important;
        }

        .remember-row {
          margin: 2px 0 22px;
        }

        .signin-btn {
          height: 48px !important;
          border-radius: 11px !important;
          font-family: 'Outfit', 'Inter', sans-serif !important;
          font-size: 15.5px !important;
          font-weight: 700 !important;
          background: linear-gradient(135deg, #166534 0%, #15803d 100%) !important;
          border-color: #166534 !important;
          box-shadow: 0 10px 22px -4px rgba(22, 101, 52, 0.26) !important;
          transition: transform 0.15s ease, box-shadow 0.15s ease !important;
        }

        .signin-btn:hover {
          background: linear-gradient(135deg, #14532d 0%, #166534 100%) !important;
          border-color: #14532d !important;
          transform: translateY(-1px);
          box-shadow: 0 14px 26px -4px rgba(20, 83, 45, 0.32) !important;
        }

        .form-footer {
          margin-top: 28px;
          padding-top: 16px;
          border-top: 1px solid #f1f5f9;
          display: flex;
          align-items: center;
          justify-content: space-between;
          gap: 10px;
          color: #94a3b8;
          font-size: 12px;
          font-weight: 500;
        }

        @media (max-width: 880px) {
          .admin-login-shell {
            grid-template-columns: 1fr;
            max-width: 480px;
            min-height: auto;
          }
          .admin-hero-panel {
            min-height: 220px;
            padding: 26px;
          }
          .hero-display-title {
            font-size: 26px;
          }
          .admin-form-panel {
            padding: 32px 26px 26px;
          }
        }
      `}</style>

      <div className="admin-login-shell">
        {/* Left Visual Showcase */}
        <section
          className="admin-hero-panel"
          aria-label="Surplify Produce Marketplace"
        >
          <span className="hero-status-pill">
            <span className="hero-live-dot" />
            Admin Console
          </span>

          <div className="hero-bottom-copy">
            <h1 className="hero-display-title">
              Fresh Surplus.
              <br />
              Zero Waste.
            </h1>
            <p className="hero-caption">
              Community marketplace &amp; delivery governance.
            </p>
            <div className="hero-chip-row">
              <span className="hero-chip">KYC Approvals</span>
              <span className="hero-chip">Dispatch Control</span>
              <span className="hero-chip">ML Insights</span>
            </div>
          </div>
        </section>

        {/* Right Authentication Form */}
        <section
          className="admin-form-panel"
          aria-label="Administrator Sign In"
        >
          <div>
            <div className="brand-header">
              <div className="brand-crop-box">
                <img src={surplifyLogo} alt="Surplify" />
              </div>
              <span className="role-pill">
                <SafetyCertificateOutlined />
                Admin
              </span>
            </div>

            <Typography.Title level={2} className="form-heading">
              Welcome back
            </Typography.Title>
            <Typography.Text className="form-subtitle">
              Sign in to your admin workspace.
            </Typography.Text>

            <Form
              form={form}
              layout="vertical"
              onFinish={onFinish}
              onFinishFailed={onFinishFailed}
              onValuesChange={() => {
                notification.destroy(LOGIN_TOAST_KEY)
              }}
              size="large"
            >
              <Form.Item
                label={
                  <Typography.Text
                    style={{ color: '#1e293b', fontWeight: 600, fontSize: 13 }}
                  >
                    Email
                  </Typography.Text>
                }
                name="email"
                rules={[
                  {
                    validator: (_, value: string | undefined) => {
                      const trimmed = (value ?? '').trim()
                      if (!trimmed) {
                        return Promise.reject(
                          new Error('Enter your email address'),
                        )
                      }
                      if (!STRICT_EMAIL_REGEX.test(trimmed)) {
                        return Promise.reject(
                          new Error(
                            'Enter a valid email address (e.g. admin@surplify.com)',
                          ),
                        )
                      }
                      return Promise.resolve()
                    },
                  },
                ]}
                style={{ marginBottom: 16 }}
                className="field-input"
              >
                <Input
                  prefix={<MailOutlined style={{ color: '#64748b' }} />}
                  placeholder="admin@surplify.com"
                  autoComplete="email"
                />
              </Form.Item>

              <Form.Item
                label={
                  <div className="field-label-row">
                    <Typography.Text
                      style={{
                        color: '#1e293b',
                        fontWeight: 600,
                        fontSize: 13,
                      }}
                    >
                      Password
                    </Typography.Text>
                    {capsLockOn && (
                      <span className="caps-lock-badge">
                        <WarningOutlined />
                        Caps Lock is ON
                      </span>
                    )}
                  </div>
                }
                name="password"
                rules={[
                  {
                    validator: (_, value: string | undefined) => {
                      const raw = value ?? ''
                      if (!raw) {
                        return Promise.reject(new Error('Enter your password'))
                      }
                      if (raw.trim().length === 0) {
                        return Promise.reject(
                          new Error('Password cannot be only spaces'),
                        )
                      }
                      if (raw.length < 6) {
                        return Promise.reject(
                          new Error('Password must be at least 6 characters'),
                        )
                      }
                      return Promise.resolve()
                    },
                  },
                ]}
                style={{ marginBottom: 12 }}
                className="field-input"
              >
                <Input.Password
                  prefix={<LockOutlined style={{ color: '#64748b' }} />}
                  placeholder="Enter your password"
                  autoComplete="current-password"
                  onKeyDown={handlePasswordKeyEvent}
                  onKeyUp={handlePasswordKeyEvent}
                  onBlur={() => setCapsLockOn(false)}
                />
              </Form.Item>

              <div className="remember-row">
                <Checkbox
                  checked={rememberEmail}
                  onChange={(e) => setRememberEmail(e.target.checked)}
                >
                  <Typography.Text
                    style={{ color: '#475569', fontSize: 13, fontWeight: 500 }}
                  >
                    Remember email
                  </Typography.Text>
                </Checkbox>
              </div>

              <Button
                type="primary"
                htmlType="submit"
                block
                loading={loading}
                icon={!loading ? <ArrowRightOutlined /> : undefined}
                iconPosition="end"
                className="signin-btn"
              >
                Sign In
              </Button>

              {isSignedInNonAdmin && (
                <div style={{ marginTop: 12, textAlign: 'center' }}>
                  <Button
                    type="link"
                    danger
                    size="small"
                    icon={<LogoutOutlined />}
                    onClick={() => void handleSwitchAccount()}
                  >
                    Sign out {user?.email ?? 'current account'}
                  </Button>
                </div>
              )}
            </Form>
          </div>

          <div className="form-footer">
            <span>Surplify Governance</span>
            <span>Protected Admin Access</span>
          </div>
        </section>
      </div>
    </div>
  )
}
