import { ReloadOutlined, HomeOutlined } from '@ant-design/icons'
import { Button, Card, Result, Space, Typography } from 'antd'
import React from 'react'

type ErrorBoundaryProps = {
  children: React.ReactNode
}

type ErrorBoundaryState = {
  hasError: boolean
  errorMessage: string | null
}

export class ErrorBoundary extends React.Component<
  ErrorBoundaryProps,
  ErrorBoundaryState
> {
  constructor(props: ErrorBoundaryProps) {
    super(props)
    this.state = {
      hasError: false,
      errorMessage: null,
    }
  }

  static getDerivedStateFromError(error: unknown): ErrorBoundaryState {
    return {
      hasError: true,
      errorMessage: error instanceof Error ? error.message : String(error),
    }
  }

  private handleReload = () => {
    this.setState({ hasError: false, errorMessage: null })
    globalThis.location.reload()
  }

  private handleHome = () => {
    this.setState({ hasError: false, errorMessage: null })
    globalThis.location.href = '/'
  }

  override render() {
    if (this.state.hasError) {
      return (
        <div
          style={{
            minHeight: '80vh',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            padding: 24,
          }}
        >
          <Card style={{ maxWidth: 560, width: '100%' }}>
            <Result
              status="error"
              title="Something went wrong in this view"
              subTitle={
                <Space direction="vertical" size={4}>
                  <Typography.Text type="secondary">
                    An unexpected UI error occurred while rendering this module. Your session and data remain safe.
                  </Typography.Text>
                  {this.state.errorMessage && (
                    <Typography.Text code style={{ fontSize: 12 }}>
                      {this.state.errorMessage}
                    </Typography.Text>
                  )}
                </Space>
              }
              extra={
                <Space>
                  <Button
                    type="primary"
                    icon={<ReloadOutlined />}
                    onClick={this.handleReload}
                  >
                    Reload Page
                  </Button>
                  <Button icon={<HomeOutlined />} onClick={this.handleHome}>
                    Back to Dashboard
                  </Button>
                </Space>
              }
            />
          </Card>
        </div>
      )
    }

    return this.props.children
  }
}
