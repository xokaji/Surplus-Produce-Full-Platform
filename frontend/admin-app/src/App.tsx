import { ConfigProvider } from 'antd'
import { AppRouter } from './app/router'

export function App() {
  return (
    <ConfigProvider>
      <AppRouter />
    </ConfigProvider>
  )
}
