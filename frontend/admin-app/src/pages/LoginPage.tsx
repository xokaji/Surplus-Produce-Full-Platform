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

export function LoginPage() {
  const navigate = useNavigate()
  const { user, isAdmin, role, signIn, signOut, loading } = useAuth()
  const [error, setError] = useState<string | null>(null)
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
      const messageText =
        e instanceof Error ? e.message : 'Unable to sign in. Please verify your email and password.'
      setError(messageText)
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
            message="Authentication Error"
            description={error}
            showIcon
            style={{ marginBottom: 20, borderRadius: 10 }}
          />
        )}

        <Form layout="vertical" onFinish={onFinish} size="large">
          <Form.Item
            label={
              <Typography.Text style={{ color: '#0f172a', fontWeight: 600, fontSize: 13 }}>
                Email address
              </Typography.Text>
            }
            name="email"
            rules={[
              { required: true, message: 'Email is required' },
              { type: 'email', message: 'Enter a valid email address' },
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
            rules={[{ required: true, message: 'Password is required' }]}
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
