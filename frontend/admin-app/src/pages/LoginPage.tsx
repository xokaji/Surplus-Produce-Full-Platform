import { Alert, Button, Form, Input, Space, Typography } from 'antd'
import { useState } from 'react'
import { Navigate, useNavigate } from 'react-router-dom'
import {
  ArrowRightOutlined,
  LockOutlined,
  LogoutOutlined,
  MailOutlined,
  SafetyCertificateOutlined,
} from '@ant-design/icons'
import { AdminAccessRequiredError, useAuth } from '../auth/AuthContext'
import surplifyLogo from '../assets/logo.png'

interface FormattedAuthError {
  title: string
  description: string
}

function formatAdminLoginError(error: unknown): FormattedAuthError {
  if (!error) {
    return {
      title: 'Authentication Failed',
      description: 'Unable to sign in. Please check your administrator credentials and try again.',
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

  // 1. Firebase Authentication Error Codes
  if (code.includes('invalid-credential') || lowerMsg.includes('invalid-credential')) {
    return {
      title: 'Incorrect Email or Password',
      description: 'The administrator email address or password you entered is incorrect. Please verify your credentials and try again.',
    }
  }
  if (code.includes('user-not-found') || lowerMsg.includes('user-not-found')) {
    return {
      title: 'Administrator Account Not Found',
      description: 'No account was found with this email address. Please check your spelling or contact the system administrator.',
    }
  }
  if (code.includes('wrong-password') || lowerMsg.includes('wrong-password')) {
    return {
      title: 'Incorrect Password',
      description: 'The password entered does not match our records. Please double-check your password and ensure Caps Lock is off.',
    }
  }
  if (code.includes('invalid-email') || lowerMsg.includes('invalid-email')) {
    return {
      title: 'Invalid Email Format',
      description: 'The email address format is invalid. Please enter a valid email address (e.g. admin@surplify.com).',
    }
  }
  if (code.includes('user-disabled') || lowerMsg.includes('user-disabled')) {
    return {
      title: 'Account Deactivated',
      description: 'This administrator account has been deactivated. Please contact platform governance support for assistance.',
    }
  }
  if (code.includes('too-many-requests') || lowerMsg.includes('too-many-requests')) {
    return {
      title: 'Account Temporarily Locked',
      description: 'Too many consecutive failed login attempts. For security reasons, access is temporarily locked. Please wait a few minutes before trying again.',
    }
  }
  if (code.includes('network-request-failed') || lowerMsg.includes('network-request-failed')) {
    return {
      title: 'Network Communication Error',
      description: 'Unable to reach the authentication service. Please check your internet connection and try again.',
    }
  }
  if (code.includes('operation-not-allowed') || lowerMsg.includes('operation-not-allowed')) {
    return {
      title: 'Sign-In Method Disabled',
      description: 'Email and password authentication is not permitted on this portal. Please contact platform governance.',
    }
  }

  // 2. HTTP Backend Response Errors (Axios)
  const status = err.response?.status
  if (status === 401) {
    return {
      title: 'Session Authentication Failed',
      description: 'Your administrator identity could not be verified by the backend governance service. Please try logging in again.',
    }
  }
  if (status === 403) {
    return {
      title: 'Administrative Access Denied',
      description: 'Your account does not possess the required administrator privileges to enter the Executive Operations Portal.',
    }
  }
  if (status === 404) {
    return {
      title: 'Administrator Profile Not Found',
      description: 'Your account was authenticated, but no administrative record was found in the governance directory.',
    }
  }
  if (status === 429) {
    return {
      title: 'Rate Limit Exceeded',
      description: 'Too many login requests from your IP address. Please wait a moment and try again.',
    }
  }
  if (status && status >= 500) {
    return {
      title: 'Governance Service Unavailable',
      description: 'The administrative platform backend is temporarily unavailable or undergoing maintenance. Please try again shortly.',
    }
  }

  // 3. Network or offline errors
  if (lowerMsg.includes('network error') || lowerMsg.includes('timeout') || lowerMsg.includes('failed to fetch')) {
    return {
      title: 'Connection Offline',
      description: 'Unable to connect to the administration server. Please verify your internet connection or backend server status.',
    }
  }

  // 4. Safe fallback for other plain error messages
  if (rawMsg && !rawMsg.includes('Firebase:') && !rawMsg.includes('AxiosError') && rawMsg.length <= 160) {
    return {
      title: 'Sign-In Error',
      description: rawMsg,
    }
  }

  return {
    title: 'Authentication Failed',
    description: 'Unable to sign in. Please verify your administrator email and password and try again.',
  }
}

export function LoginPage() {
  const navigate = useNavigate()
  const { user, isAdmin, role, signIn, signOut, loading } = useAuth()
  const [error, setError] = useState<FormattedAuthError | null>(null)
  const [nonAdminAlert, setNonAdminAlert] = useState<boolean>(false)

  // Redirect already-authenticated Admin users straight to the dashboard
  if (!loading && user && isAdmin) {
    return <Navigate to="/" replace />
  }

  const isSignedInNonAdmin = Boolean(!loading && user && role !== 'Admin')

  const onFinish = async (values: { email: string; password: string }) => {
    setError(null)
    setNonAdminAlert(false)
    try {
      await signIn(values.email, values.password)
      navigate('/', { replace: true })
    } catch (e: unknown) {
      if (e instanceof AdminAccessRequiredError) {
        setNonAdminAlert(true)
        return
      }
      setError(formatAdminLoginError(e))
    }
  }

  const handleSwitchAccount = async () => {
    setError(null)
    setNonAdminAlert(false)
    await signOut()
  }

  return (
    <div className="login-page">
      <style>{`
        .login-page {
          min-height: 100vh;
          display: flex;
          align-items: center;
          justify-content: center;
          padding: 24px;
          background:
            radial-gradient(circle at top, rgba(255,255,255,0.92), transparent 34%),
            radial-gradient(circle at 12% 18%, rgba(22,101,52,0.12), transparent 26%),
            radial-gradient(circle at 88% 20%, rgba(210,125,45,0.10), transparent 24%),
            linear-gradient(180deg, #eef4ea 0%, #f6f2eb 100%);
          font-family: 'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, sans-serif;
          position: relative;
          overflow: hidden;
        }
        .login-page::before,
        .login-page::after {
          content: '';
          position: absolute;
          border-radius: 50%;
          pointer-events: none;
          z-index: 0;
          opacity: 0.9;
        }
        .login-page::before {
          width: 280px;
          height: 280px;
          top: -80px;
          right: -80px;
          background: radial-gradient(circle, rgba(255,255,255,0.45) 0%, rgba(255,255,255,0.08) 55%, transparent 75%);
          animation: drift 16s ease-in-out infinite;
        }
        .login-page::after {
          width: 220px;
          height: 220px;
          bottom: -70px;
          left: -70px;
          background: radial-gradient(circle, rgba(210,125,45,0.14) 0%, rgba(210,125,45,0.06) 42%, transparent 74%);
          animation: drift 18s ease-in-out infinite reverse;
        }
        .auth-card {
          width: 100%;
          max-width: 452px;
          padding: 40px 36px 30px;
          border-radius: 28px;
          background: rgba(255,255,255,0.92);
          border: 1px solid rgba(255,255,255,0.78);
          box-shadow: 0 24px 60px -22px rgba(20,40,25,0.24);
          backdrop-filter: blur(18px);
          position: relative;
          z-index: 1;
        }
        .login-bubble {
          position: absolute;
          border-radius: 50%;
          pointer-events: none;
          z-index: 0;
          animation: bubbleFloat 14s ease-in-out infinite;
          box-shadow: inset 0 0 0 1px rgba(255,255,255,0.35);
        }
        .bubble-a {
          width: 180px;
          height: 180px;
          top: 10%;
          left: 10%;
          background: radial-gradient(circle at 34% 30%, rgba(255,255,255,0.72), rgba(255,255,255,0.20) 42%, rgba(122,168,116,0.16) 100%);
        }
        .bubble-b {
          width: 110px;
          height: 110px;
          top: 18%;
          right: 14%;
          background: radial-gradient(circle at 35% 35%, rgba(255,255,255,0.65), rgba(122,168,116,0.14) 48%, rgba(30,77,43,0.08) 100%);
          animation-duration: 17s;
        }
        .bubble-c {
          width: 78px;
          height: 78px;
          bottom: 18%;
          right: 22%;
          background: radial-gradient(circle at 35% 35%, rgba(255,255,255,0.58), rgba(210,125,45,0.18) 50%, rgba(210,125,45,0.06) 100%);
          animation-duration: 13s;
        }
        .bubble-d {
          width: 150px;
          height: 150px;
          bottom: 10%;
          left: 16%;
          background: radial-gradient(circle at 40% 35%, rgba(255,255,255,0.62), rgba(255,255,255,0.18) 40%, rgba(78,128,91,0.14) 100%);
          animation-duration: 19s;
        }
        .brand-wrap {
          display: flex;
          justify-content: center;
          margin-bottom: 20px;
        }
        .brand-logo {
          display: block;
          width: 100%;
          max-width: 280px;
          height: auto;
        }
        .login-kicker {
          display: inline-flex;
          align-items: center;
          justify-content: center;
          width: 100%;
          margin-bottom: 16px;
        }
        .login-kicker span {
          padding: 6px 14px;
          border-radius: 999px;
          background: rgba(22,101,52,0.09);
          border: 1px solid rgba(22,101,52,0.16);
          color: #166534;
          font-size: 11px;
          font-weight: 700;
          letter-spacing: 0.08em;
          text-transform: uppercase;
        }
        .login-title {
          color: #0f172a !important;
          text-align: center;
          letter-spacing: -0.03em;
          margin: 0 0 8px !important;
        }
        .login-subtitle {
          display: block;
          text-align: center;
          color: #475569;
          line-height: 1.6;
          margin-bottom: 24px;
        }
        .field-input .ant-input,
        .field-input .ant-input-affix-wrapper {
          border-radius: 12px !important;
          padding: 11px 14px !important;
          background: #f8fafc !important;
          border-color: #cbd5e1 !important;
          transition: border-color 0.15s ease, box-shadow 0.15s ease, background 0.15s ease;
        }
        .field-input .ant-input-affix-wrapper:hover,
        .field-input .ant-input:hover {
          border-color: #15803d !important;
        }
        .field-input .ant-input-affix-wrapper-focused,
        .field-input .ant-input:focus {
          border-color: #166534 !important;
          background: #ffffff !important;
          box-shadow: 0 0 0 3px rgba(22,101,52,0.12) !important;
        }
        .field-input input {
          color: #0f172a !important;
          -webkit-text-fill-color: #0f172a !important;
          caret-color: #166534;
        }
        .field-input input::placeholder {
          color: #94a3b8 !important;
          -webkit-text-fill-color: #94a3b8 !important;
        }
        .signin-btn {
          height: 48px !important;
          border-radius: 12px !important;
          font-size: 15px !important;
          font-weight: 600 !important;
          background: linear-gradient(135deg, #166534 0%, #15803d 100%) !important;
          border-color: #166534 !important;
          letter-spacing: 0.01em;
          box-shadow: 0 10px 24px rgba(22,101,52,0.22) !important;
        }
        .signin-btn:hover {
          background: linear-gradient(135deg, #14532d 0%, #166534 100%) !important;
          border-color: #14532d !important;
          transform: translateY(-1px);
        }
        .footer-note {
          display: flex;
          align-items: center;
          justify-content: center;
          gap: 6px;
          margin-top: 24px;
          color: #64748b;
          font-size: 12px;
        }
        @keyframes bubbleFloat {
          0% { transform: translate3d(0, 0, 0) scale(1); }
          50% { transform: translate3d(0, -16px, 0) scale(1.03); }
          100% { transform: translate3d(0, 0, 0) scale(1); }
        }
        @keyframes drift {
          0% { transform: translate3d(0, 0, 0) scale(1); }
          50% { transform: translate3d(0, 12px, 0) scale(1.05); }
          100% { transform: translate3d(0, 0, 0) scale(1); }
        }
      `}</style>

      <span aria-hidden="true" className="login-bubble bubble-a" style={{ animationDelay: '-1.4s' }} />
      <span aria-hidden="true" className="login-bubble bubble-b" style={{ animationDelay: '-4.1s' }} />
      <span aria-hidden="true" className="login-bubble bubble-c" style={{ animationDelay: '-2.6s' }} />
      <span aria-hidden="true" className="login-bubble bubble-d" style={{ animationDelay: '-3.3s' }} />

      <div className="auth-card">
        <div className="brand-wrap">
          <img className="brand-logo" src={surplifyLogo} alt="Surplify logo" />
        </div>

        <div className="login-kicker">
          <span>Executive Operations Portal</span>
        </div>

        <Typography.Title level={2} className="login-title">
          Welcome back
        </Typography.Title>
        <Typography.Text className="login-subtitle">
          Sign in with your administrator credentials to manage marketplace governance, KYC, and community intelligence.
        </Typography.Text>

        {(isSignedInNonAdmin || nonAdminAlert) && (
          <Alert
            type="error"
            showIcon
            message="Administrator Access Required"
            description={
              <Space direction="vertical" size={10} style={{ width: '100%' }}>
                <span>
                  This account ({user?.email ?? 'current user'}) does not have Administrator privileges. Please sign in with an authorized Admin account.
                </span>
                <Button
                  size="small"
                  danger
                  icon={<LogoutOutlined />}
                  onClick={handleSwitchAccount}
                >
                  Sign Out & Switch Account
                </Button>
              </Space>
            }
            style={{ marginBottom: 20, borderRadius: 10 }}
          />
        )}

        {error && !nonAdminAlert && (
          <Alert
            type="error"
            message={error.title}
            description={error.description}
            showIcon
            closable
            onClose={() => setError(null)}
            style={{ marginBottom: 20, borderRadius: 10 }}
          />
        )}

        <Form
          layout="vertical"
          onFinish={onFinish}
          onValuesChange={() => {
            if (error) setError(null)
          }}
          size="large"
        >
          <Form.Item
            label={
              <Typography.Text style={{ color: '#0f172a', fontWeight: 600, fontSize: 13 }}>
                Email address
              </Typography.Text>
            }
            name="email"
            rules={[
              { required: true, message: 'Please enter your administrator email address' },
              { type: 'email', message: 'Please enter a valid email address (e.g. admin@surplify.com)' },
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
              <Typography.Text style={{ color: '#0f172a', fontWeight: 600, fontSize: 13 }}>
                Password
              </Typography.Text>
            }
            name="password"
            rules={[
              { required: true, message: 'Please enter your administrator password' },
              { min: 6, message: 'Password must be at least 6 characters' },
            ]}
            style={{ marginBottom: 24 }}
            className="field-input"
          >
            <Input.Password
              prefix={<LockOutlined style={{ color: '#64748b' }} />}
              placeholder="Enter your password"
              autoComplete="current-password"
            />
          </Form.Item>

          <Button
            type="primary"
            htmlType="submit"
            block
            loading={loading}
            icon={!loading ? <ArrowRightOutlined /> : undefined}
            iconPosition="end"
            className="signin-btn"
          >
            Sign In to Admin Console
          </Button>
        </Form>

        <div className="footer-note">
          <SafetyCertificateOutlined />
          <Typography.Text style={{ color: '#64748b', fontSize: 12 }}>
            Secured access • Surplify Marketplace Governance
          </Typography.Text>
        </div>
      </div>
    </div>
  )
}
