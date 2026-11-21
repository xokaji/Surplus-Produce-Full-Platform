import { BarChart, LineChart, PieChart } from 'echarts/charts'
import {
  GridComponent,
  LegendComponent,
  TitleComponent,
  TooltipComponent,
} from 'echarts/components'
import * as echarts from 'echarts/core'
import type { EChartsCoreOption } from 'echarts/core'
import { CanvasRenderer } from 'echarts/renderers'
import { useEffect, useMemo, useRef } from 'react'
import { useThemeMode } from '../app/theme'

echarts.use([
  LineChart,
  BarChart,
  PieChart,
  GridComponent,
  TooltipComponent,
  LegendComponent,
  TitleComponent,
  CanvasRenderer,
])

export type ChartThemeTokens = {
  isDark: boolean
  text: string
  muted: string
  border: string
  surface: string
  subtle: string
  tooltipBg: string
  tooltipBorder: string
  tooltipText: string
}

export function useChartThemeTokens(): ChartThemeTokens {
  const { mode } = useThemeMode()
  return useMemo(() => {
    const isDark = mode === 'dark'
    return {
      isDark,
      text: isDark ? '#f8fafc' : '#0f172a',
      muted: isDark ? '#94a3b8' : '#64748b',
      border: isDark ? '#334155' : '#e2e8f0',
      surface: isDark ? '#1e293b' : '#ffffff',
      subtle: isDark ? '#0f172a' : '#f1f5f9',
      tooltipBg: isDark ? 'rgba(15, 23, 42, 0.96)' : 'rgba(15, 23, 42, 0.94)',
      tooltipBorder: isDark ? '#334155' : '#1e293b',
      tooltipText: '#f8fafc',
    }
  }, [mode])
}

const CHART_FONT_FAMILY =
  "'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif"

type EChartProps = {
  option: EChartsCoreOption
  height?: number
  className?: string
}

/**
 * Lightweight tree-shaken Apache ECharts container with automatic resize & theme sync.
 */
export function EChart({ option, height = 280, className }: EChartProps) {
  const containerRef = useRef<HTMLDivElement | null>(null)
  const chartRef = useRef<echarts.ECharts | null>(null)

  useEffect(() => {
    const el = containerRef.current
    if (!el) return

    const instance = echarts.init(el, undefined, { renderer: 'canvas' })
    chartRef.current = instance

    const resizeObserver = new ResizeObserver(() => {
      instance.resize()
    })
    resizeObserver.observe(el)

    return () => {
      resizeObserver.disconnect()
      instance.dispose()
      chartRef.current = null
    }
  }, [])

  useEffect(() => {
    chartRef.current?.setOption(
      {
        textStyle: { fontFamily: CHART_FONT_FAMILY },
        ...option,
      },
      { notMerge: true, lazyUpdate: true },
    )
  }, [option])

  return (
    <div
      ref={containerRef}
      className={className}
      style={{ width: '100%', height }}
    />
  )
}
