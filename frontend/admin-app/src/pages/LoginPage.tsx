import { Alert, Button, Form, Input, Typography } from 'antd'
import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { ArrowRightOutlined, LockOutlined, MailOutlined, SafetyCertificateOutlined } from '@ant-design/icons'
import { useAuth } from '../auth/AuthContext'
import surplifyLogo from '../../../user_app/assets/logos/logo1.png'

export function LoginPage() {
  const navigate = useNavigate()
  const { signIn, loading } = useAuth()
  const [error, setError] = useState<string | null>(null)

  const onFinish = async (values: { email: string; password: string }) => {
    setError(null)
    try {
      await signIn(values.email, values.password)
      navigate('/')
    } catch (e: any) {
      setError(e?.message ?? 'Login failed')
    }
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
            radial-gradient(circle at top, rgba(255,255,255,0.9), transparent 34%),
            radial-gradient(circle at 12% 18%, rgba(78,128,91,0.12), transparent 24%),
            radial-gradient(circle at 88% 20%, rgba(210,125,45,0.10), transparent 22%),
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
          max-width: 440px;
          padding: 40px 36px 30px;
          border-radius: 28px;
          background: rgba(255,255,255,0.84);
          border: 1px solid rgba(255,255,255,0.72);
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
          margin-bottom: 22px;
        }
        .brand-logo {
          display: block;
          width: 100%;
          max-width: 360px;
          height: auto;
        }
        .login-kicker {
          display: inline-flex;
          align-items: center;
          justify-content: center;
          width: 100%;
          margin-bottom: 20px;
        }
        .login-kicker span {
          padding: 6px 12px;
          border-radius: 999px;
          background: rgba(30,77,43,0.08);
          border: 1px solid rgba(30,77,43,0.12);
          color: #1e4d2b;
          font-size: 12px;
          font-weight: 600;
          letter-spacing: 0.08em;
          text-transform: uppercase;
        }
        .login-title {
          color: #1c281f !important;
          text-align: center;
          letter-spacing: -0.03em;
          margin: 0 0 8px !important;
        }
        .login-subtitle {
          display: block;
          text-align: center;
          color: #4b564d;
          line-height: 1.65;
          margin-bottom: 28px;
        }
        .field-input .ant-input,
        .field-input .ant-input-affix-wrapper {
          border-radius: 14px !important;
          padding: 12px 15px !important;
          background: #f7f8f4 !important;
          border-color: #dfe6de !important;
          transition: border-color 0.15s ease, box-shadow 0.15s ease, background 0.15s ease;
        }
        .field-input .ant-input-affix-wrapper:hover,
        .field-input .ant-input:hover {
          border-color: #adc7b1 !important;
        }
        .field-input .ant-input-affix-wrapper-focused,
        .field-input .ant-input:focus {
          border-color: #1e4d2b !important;
          background: #ffffff !important;
          box-shadow: 0 0 0 3px rgba(30,77,43,0.10) !important;
        }
        .field-input input {
          color: #1c281f !important;
          -webkit-text-fill-color: #1c281f !important;
          caret-color: #1e4d2b;
        }
        .field-input input::placeholder {
          color: #a8b3ab !important;
          -webkit-text-fill-color: #a8b3ab !important;
        }
        .signin-btn {
          height: 50px !important;
          border-radius: 14px !important;
          font-size: 15px !important;
          font-weight: 600 !important;
          background: linear-gradient(135deg, #1e4d2b 0%, #24592f 100%) !important;
          border-color: #1e4d2b !important;
          letter-spacing: 0.02em;
          box-shadow: 0 10px 24px rgba(30,77,43,0.22) !important;
        }
        .signin-btn:hover {
          background: linear-gradient(135deg, #24592f 0%, #2d6a36 100%) !important;
          border-color: #24592f !important;
          box-shadow: 0 14px 28px rgba(30,77,43,0.24) !important;
          transform: translateY(-1px);
        }
        .signin-btn:active {
          transform: translateY(0);
        }
        .footer-note {
          display: flex;
          align-items: center;
          justify-content: center;
          gap: 6px;
          margin-top: 26px;
          color: #8a948c;
          font-size: 12px;
        }
        .footer-note .anticon {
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
          <span>Admin Portal</span>
        </div>

        <Typography.Title level={2} className="login-title">
          Welcome back
        </Typography.Title>
        <Typography.Text className="login-subtitle">
          Sign in to your admin account to continue managing the platform.
        </Typography.Text>

        {error && (
          <Alert
            type="error"
            message={error}
            showIcon
            style={{ marginBottom: 20, borderRadius: 8 }}
          />
        )}

        <Form layout="vertical" onFinish={onFinish} size="large">
          <Form.Item
            label={
              <Typography.Text style={{ color: '#1C281F', fontWeight: 500, fontSize: 13 }}>
                Email address
              </Typography.Text>
            }
            name="email"
            rules={[{ required: true, message: 'Email is required' }]}
            style={{ marginBottom: 16 }}
            className="field-input"
          >
            <Input
              prefix={<MailOutlined style={{ color: '#8A948C' }} />}
              placeholder="admin@surplify.com"
            />
          </Form.Item>

          <Form.Item
            label={
              <Typography.Text style={{ color: '#1C281F', fontWeight: 500, fontSize: 13 }}>
                Password
              </Typography.Text>
            }
            name="password"
            rules={[{ required: true, message: 'Password is required' }]}
            style={{ marginBottom: 24 }}
            className="field-input"
          >
            <Input.Password
              prefix={<LockOutlined style={{ color: '#8A948C' }} />}
              placeholder="Enter your password"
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
            Sign In
          </Button>
        </Form>

        <div className="footer-note">
          <SafetyCertificateOutlined />
          <Typography.Text style={{ color: '#8A948C', fontSize: 12 }}>
            Secured access - Surplify Admin Console - v1.0
          </Typography.Text>
        </div>
      </div>
    </div>
  )
}
