import { Alert, Button, Form, Input, Typography } from 'antd'
import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { useAuth } from '../auth/AuthContext'
import {
  EnvironmentOutlined,
  LockOutlined,
  MailOutlined,
  ArrowRightOutlined,
  SafetyCertificateOutlined,
} from '@ant-design/icons'
import organicProduceBg from '../assets/organic_produce_login.png'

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
          display: flex;
          min-height: 100vh;
          font-family: 'Inter', -apple-system, BlinkMacSystemFont, sans-serif;
        }
        .login-left {
          flex: 1.1;
          position: relative;
          overflow: hidden;
          display: none;
        }
        @media (min-width: 900px) {
          .login-left { display: block; }
        }
        .login-right {
          flex: 1;
          min-width: 0;
          display: flex;
          align-items: center;
          justify-content: center;
          padding: 40px 24px;
          background:
            radial-gradient(circle at 15% 10%, rgba(30,77,43,0.16) 0%, transparent 50%),
            radial-gradient(circle at 90% 85%, rgba(210,125,45,0.09) 0%, transparent 45%),
            #E7EFE8;
          position: relative;
        }
        .auth-card {
          width: 100%;
          max-width: 400px;
          background: #ffffff;
          border-radius: 20px;
          padding: 44px 40px;
          box-shadow: 0 1px 2px rgba(20,40,25,0.04), 0 20px 48px -12px rgba(20,40,25,0.10);
          border: 1px solid #EEF1EC;
        }
        .field-input .ant-input,
        .field-input .ant-input-affix-wrapper {
          border-radius: 10px !important;
          padding: 11px 14px !important;
          background: #F8F9FA !important;
          border-color: #E2E8E4 !important;
          transition: border-color 0.15s ease, box-shadow 0.15s ease, background 0.15s ease;
        }
        .field-input .ant-input-affix-wrapper:hover,
        .field-input .ant-input:hover {
          border-color: #B9CDBE !important;
        }
        .field-input .ant-input-affix-wrapper-focused,
        .field-input .ant-input:focus {
          border-color: #1E4D2B !important;
          background: #ffffff !important;
          box-shadow: 0 0 0 3px rgba(30,77,43,0.10) !important;
        }
        .field-input input {
          color: #1C281F !important;
          -webkit-text-fill-color: #1C281F !important;
          caret-color: #1E4D2B;
        }
        .field-input input::placeholder {
          color: #A8B3AB !important;
          -webkit-text-fill-color: #A8B3AB !important;
        }
        .field-input input:-webkit-autofill,
        .field-input input:-webkit-autofill:hover,
        .field-input input:-webkit-autofill:focus {
          -webkit-text-fill-color: #1C281F !important;
          -webkit-box-shadow: 0 0 0px 1000px #F1F4F1 inset !important;
          box-shadow: 0 0 0px 1000px #F1F4F1 inset !important;
          transition: background-color 5000s ease-in-out 0s;
        }
        .signin-btn {
          height: 50px !important;
          border-radius: 10px !important;
          font-size: 15px !important;
          font-weight: 600 !important;
          background: #1E4D2B !important;
          border-color: #1E4D2B !important;
          letter-spacing: 0.02em;
          box-shadow: 0 2px 8px rgba(30,77,43,0.28) !important;
          transition: transform 0.15s ease, box-shadow 0.15s ease, background 0.15s ease !important;
        }
        .signin-btn:hover {
          background: #24592F !important;
          border-color: #24592F !important;
          box-shadow: 0 6px 18px rgba(30,77,43,0.32) !important;
          transform: translateY(-1px);
        }
        .signin-btn:active {
          transform: translateY(0);
        }
        @keyframes fadeInUp {
          from { opacity: 0; transform: translateY(10px); }
          to { opacity: 1; transform: translateY(0); }
        }
        .animate-fadeInUp {
          animation: fadeInUp 0.5s ease both;
        }
      `}</style>

      {/* ── Left Panel ─────────────────────────────────────────── */}
      <div
        className="login-left"
        style={{
          backgroundImage: `url(${organicProduceBg})`,
          backgroundSize: 'cover',
          backgroundPosition: 'center',
        }}
      >
        <div
          style={{
            position: 'absolute',
            inset: 0,
            background:
              'linear-gradient(160deg, rgba(30,77,43,0.92) 0%, rgba(30,77,43,0.65) 50%, rgba(20,50,28,0.85) 100%)',
            zIndex: 1,
          }}
        />
        <div
          style={{
            position: 'absolute',
            top: -80,
            right: -80,
            width: 320,
            height: 320,
            borderRadius: '50%',
            background: 'rgba(78,128,91,0.18)',
            zIndex: 0,
          }}
        />
        <div
          style={{
            position: 'absolute',
            bottom: -60,
            left: -60,
            width: 240,
            height: 240,
            borderRadius: '50%',
            background: 'rgba(210,125,45,0.12)',
            zIndex: 0,
          }}
        />

        <div
          style={{
            position: 'relative',
            zIndex: 2,
            height: '100%',
            display: 'flex',
            flexDirection: 'column',
            justifyContent: 'space-between',
            padding: '56px 52px',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
            <div
              style={{
                width: 38,
                height: 38,
                borderRadius: 10,
                background: 'rgba(255,255,255,0.15)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                backdropFilter: 'blur(4px)',
                border: '1px solid rgba(255,255,255,0.2)',
              }}
            >
              <EnvironmentOutlined style={{ color: '#fff', fontSize: 18 }} />
            </div>
            <Typography.Text
              style={{
                color: '#fff',
                fontFamily: "'Plus Jakarta Sans', sans-serif",
                fontSize: 22,
                fontWeight: 700,
                letterSpacing: '0.02em',
              }}
            >
              Surplify
            </Typography.Text>
          </div>

          <div className="animate-fadeInUp">
            <Typography.Title
              level={1}
              style={{
                color: '#ffffff',
                fontFamily: "'Plus Jakarta Sans', sans-serif",
                fontSize: 48,
                fontWeight: 800,
                lineHeight: 1.12,
                margin: 0,
                marginBottom: 16,
              }}
            >
              Less Waste,
              <br />
              More Impact.
            </Typography.Title>
            <Typography.Text
              style={{
                color: 'rgba(255,255,255,0.70)',
                fontSize: 16,
                lineHeight: 1.6,
                display: 'block',
                maxWidth: 380,
              }}
            >
              Manage your surplus produce platform, connect farmers, buyers and
              drivers all in one place.
            </Typography.Text>
          </div>

          <div style={{ display: 'flex', gap: 10, flexWrap: 'wrap' }}>
            {['🌱 Farmer Stores', '📦 Surplus Stock', '🚚 Driver Network', '📊 Analytics'].map(
              (label) => (
                <div
                  key={label}
                  style={{
                    padding: '6px 14px',
                    borderRadius: 20,
                    background: 'rgba(255,255,255,0.12)',
                    border: '1px solid rgba(255,255,255,0.2)',
                    color: 'rgba(255,255,255,0.85)',
                    fontSize: 13,
                    fontWeight: 500,
                    backdropFilter: 'blur(4px)',
                    whiteSpace: 'nowrap',
                  }}
                >
                  {label}
                </div>
              ),
            )}
          </div>
        </div>
      </div>

      {/* ── Right Panel ─────────────────────────────────────────── */}
      <div className="login-right">
        <div className="auth-card animate-fadeInUp">
          {/* Portal badge */}
          <div
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: 6,
              padding: '5px 12px',
              borderRadius: 20,
              background: 'rgba(30,77,43,0.08)',
              border: '1px solid rgba(30,77,43,0.15)',
              marginBottom: 24,
            }}
          >
            <EnvironmentOutlined style={{ color: '#1E4D2B', fontSize: 12 }} />
            <Typography.Text
              style={{
                color: '#1E4D2B',
                fontSize: 12,
                fontWeight: 600,
                letterSpacing: '0.06em',
                textTransform: 'uppercase',
              }}
            >
              Admin Portal
            </Typography.Text>
          </div>

          <Typography.Title
            level={2}
            style={{
              fontFamily: "'Plus Jakarta Sans', sans-serif",
              fontSize: 30,
              fontWeight: 800,
              color: '#1C281F',
              margin: 0,
              marginBottom: 6,
            }}
          >
            Welcome back
          </Typography.Title>
          <Typography.Text
            style={{
              color: '#4B564D',
              fontSize: 14,
              display: 'block',
              marginBottom: 32,
            }}
          >
            Sign in to your admin account to continue.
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

          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              gap: 6,
              marginTop: 28,
            }}
          >
            <SafetyCertificateOutlined style={{ color: '#8A948C', fontSize: 12 }} />
            <Typography.Text style={{ color: '#8A948C', fontSize: 12 }}>
              Secured access · Surplify Admin Console · v1.0
            </Typography.Text>
          </div>
        </div>
      </div>
    </div>
  )
}
