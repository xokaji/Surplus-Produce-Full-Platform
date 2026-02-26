import { ConfigProvider, theme as antdTheme } from 'antd'
import { AppRouter } from './app/router'
import { useThemeMode } from './app/theme'

export function App() {
  const { mode } = useThemeMode()

  return (
    <ConfigProvider
      theme={{
        algorithm:
          mode === 'dark' ? antdTheme.darkAlgorithm : antdTheme.defaultAlgorithm,
      }}
    >
      <AppRouter />
    </ConfigProvider>
  )
}
