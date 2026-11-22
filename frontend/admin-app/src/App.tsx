import { App as AntdApp, ConfigProvider, theme as antdTheme } from 'antd'
import { AppRouter } from './app/router'
import { useThemeMode } from './app/theme'

export function App() {
  const { mode } = useThemeMode()
  const isDark = mode === 'dark'

  return (
    <ConfigProvider
      theme={{
        algorithm: isDark ? antdTheme.darkAlgorithm : antdTheme.defaultAlgorithm,
        token: {
          // Primary sustainability emerald palette
          colorPrimary: isDark ? '#22c55e' : '#166534',
          colorSuccess: '#16a34a',
          colorWarning: '#d97706',
          colorError: '#dc2626',
          colorInfo: '#0284c7',

          // Backgrounds
          colorBgLayout: isDark ? '#0f172a' : '#f8fafc',
          colorBgContainer: isDark ? '#1e293b' : '#ffffff',
          colorBgElevated: isDark ? '#1e293b' : '#ffffff',

          // Text
          colorText: isDark ? '#f8fafc' : '#0f172a',
          colorTextSecondary: isDark ? '#94a3b8' : '#475569',
          colorTextTertiary: isDark ? '#64748b' : '#64748b',
          colorTextQuaternary: isDark ? '#475569' : '#94a3b8',

          // Borders
          colorBorder: isDark ? '#334155' : '#e2e8f0',
          colorBorderSecondary: isDark ? '#1e293b' : '#f1f5f9',

          // Typography
          fontFamily:
            "'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif",
          fontFamilyCode:
            "'JetBrains Mono', ui-monospace, SFMono-Regular, Menlo, monospace",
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
        },
        components: {
          Layout: {
            siderBg: '#163A24',
            triggerBg: 'rgba(0,0,0,0.25)',
            triggerColor: 'rgba(255,255,255,0.75)',
            headerBg: isDark ? '#1e293b' : '#ffffff',
            headerHeight: 64,
            bodyBg: isDark ? '#0f172a' : '#f8fafc',
          },
          Menu: {
            darkItemBg: 'transparent',
            darkSubMenuItemBg: 'transparent',
            darkItemSelectedBg: 'rgba(34, 197, 94, 0.22)',
            darkItemColor: 'rgba(255,255,255,0.78)',
            darkItemSelectedColor: '#FFFFFF',
            darkItemHoverBg: 'rgba(255,255,255,0.09)',
            darkItemHoverColor: '#FFFFFF',
            itemBorderRadius: 10,
          },
          Button: {
            primaryColor: '#FFFFFF',
            borderRadius: 9,
            fontWeight: 600,
          },
          Input: {
            borderRadius: 8,
            activeBorderColor: isDark ? '#22c55e' : '#15803d',
            hoverBorderColor: isDark ? '#22c55e' : '#15803d',
          },
          Card: {
            borderRadius: 14,
          },
          Table: {
            headerBg: isDark ? '#0f172a' : '#f8fafc',
            headerColor: isDark ? '#94a3b8' : '#475569',
            borderColor: isDark ? '#334155' : '#e2e8f0',
            rowHoverBg: isDark ? 'rgba(34, 197, 94, 0.08)' : '#f0fdf4',
          },
          Segmented: {
            itemSelectedBg: isDark ? '#166534' : '#166534',
            itemSelectedColor: '#FFFFFF',
            trackBg: isDark ? '#0f172a' : '#f1f5f9',
          },
          Tag: {
            borderRadius: 6,
          },
          Statistic: {
            titleFontSize: 13,
            contentFontSize: 26,
          },
        },
      }}
    >
      <AntdApp
        notification={{
          placement: 'bottomRight',
          bottom: 24,
          maxCount: 2,
        }}
      >
        <AppRouter />
      </AntdApp>
    </ConfigProvider>
  )
}
