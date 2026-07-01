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
        token: {
          // Primary palette
          colorPrimary: '#1E4D2B',
          colorSuccess: '#4E805B',
          colorWarning: '#D27D2D',
          colorError: '#C0392B',
          colorInfo: '#4E805B',

          // Backgrounds
          colorBgLayout: '#F8F9FA',
          colorBgContainer: '#FFFFFF',

          // Text
          colorText: '#1C281F',
          colorTextSecondary: '#606C62',
          colorTextTertiary: '#8E9B90',
          colorTextQuaternary: '#B5BEB7',

          // Borders
          colorBorder: '#E2E8E4',
          colorBorderSecondary: '#EDF1EE',

          // Typography
          fontFamily: "'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif",
          fontSize: 14,
          fontSizeLG: 16,
          fontSizeXL: 20,

          // Shape
          borderRadius: 10,
          borderRadiusLG: 14,
          borderRadiusSM: 6,

          // Motion
          motionDurationMid: '0.2s',
          motionDurationSlow: '0.3s',

          // Shadows
          boxShadow:
            '0 1px 3px rgba(28, 40, 31, 0.07), 0 4px 12px rgba(28, 40, 31, 0.04)',
          boxShadowSecondary:
            '0 4px 16px rgba(28, 40, 31, 0.12), 0 8px 32px rgba(28, 40, 31, 0.06)',
        },
        components: {
          Layout: {
            siderBg: '#1E4D2B',
            triggerBg: 'rgba(0,0,0,0.25)',
            triggerColor: 'rgba(255,255,255,0.7)',
            headerBg: '#FFFFFF',
            headerHeight: 64,
          },
          Menu: {
            darkItemBg: 'transparent',
            darkSubMenuItemBg: 'transparent',
            darkItemSelectedBg: 'rgba(78, 128, 91, 0.30)',
            darkItemColor: 'rgba(255,255,255,0.72)',
            darkItemSelectedColor: '#FFFFFF',
            darkItemHoverBg: 'rgba(255,255,255,0.09)',
            darkItemHoverColor: '#FFFFFF',
            itemBorderRadius: 10,
          },
          Button: {
            primaryColor: '#FFFFFF',
            borderRadius: 10,
            fontWeight: 600,
          },
          Input: {
            borderRadius: 8,
            activeBorderColor: '#4E805B',
            hoverBorderColor: '#4E805B',
            activeShadow: '0 0 0 2px rgba(78, 128, 91, 0.15)',
          },
          Card: {
            borderRadius: 14,
            boxShadow:
              '0 1px 3px rgba(28, 40, 31, 0.07), 0 4px 12px rgba(28, 40, 31, 0.04)',
          },
          Table: {
            headerBg: '#F4F6F5',
            headerColor: '#606C62',
            borderColor: '#E2E8E4',
            rowHoverBg: '#F8FAF8',
          },
          Segmented: {
            itemSelectedBg: '#1E4D2B',
            itemSelectedColor: '#FFFFFF',
            trackBg: '#EDF1EE',
          },
          Tag: {
            borderRadius: 6,
          },
          Statistic: {
            titleFontSize: 13,
            contentFontSize: 28,
          },
        },
      }}
    >
      <AppRouter />
    </ConfigProvider>
  )
}
