import {
  CarOutlined,
  CheckCircleOutlined,
  ControlOutlined,
  DollarCircleOutlined,
  EnvironmentOutlined,
  ExperimentOutlined,
  ReloadOutlined,
  SaveOutlined,
  SwapRightOutlined,
  ThunderboltOutlined,
} from '@ant-design/icons'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import {
  Badge,
  Button,
  Card,
  Col,
  Divider,
  Form,
  InputNumber,
  Row,
  Slider,
  Space,
  Statistic,
  Table,
  Tag,
  Typography,
  message,
} from 'antd'
import type { ColumnsType } from 'antd/es/table'
import { useEffect, useMemo, useState } from 'react'
import {
  getDeliveryFeeConfig,
  updateDeliveryFeeConfig,
} from '../api/admin'
import { getCommunityAnalytics } from '../api/analytics'
import type { DeliveryFeeConfig } from '../api/types'
import { useThemeMode } from '../app/theme'
import { useAuth } from '../auth/AuthContext'

interface TariffPreset {
  key: string
  title: string
  badge: string
  tagColor: string
  config: DeliveryFeeConfig
}

const DEFAULT_TARIFF: DeliveryFeeConfig = {
  baseFee: 40,
  perKmRate: 30,
  minimumFee: 60,
  maximumFee: 500,
  activePreset: 'standard',
}

const TARIFF_PRESETS: TariffPreset[] = [
  {
    key: 'standard',
    title: 'Standard',
    badge: 'Default',
    tagColor: 'success',
    config: DEFAULT_TARIFF,
  },
  {
    key: 'fuel_boost',
    title: 'Peak / Rain Boost',
    badge: 'Driver Supply',
    tagColor: 'processing',
    config: {
      baseFee: 60,
      perKmRate: 40,
      minimumFee: 90,
      maximumFee: 500,
      activePreset: 'fuel_boost',
    },
  },
  {
    key: 'harvest_promo',
    title: 'Surplus Clearance',
    badge: 'Low Fee',
    tagColor: 'gold',
    config: {
      baseFee: 20,
      perKmRate: 20,
      minimumFee: 40,
      maximumFee: 250,
      activePreset: 'harvest_promo',
    },
  },
]

const GEOFENCE_DISTANCES_KM = [0.5, 1.0, 2.0, 3.5, 5.0] as const

function calculateClampedFee(
  distanceKm: number,
  cfg: DeliveryFeeConfig,
): { raw: number; clamped: number } {
  const safeDist = Math.max(0, Number(distanceKm) || 0)
  const base = Number(cfg.baseFee) || 0
  const rate = Number(cfg.perKmRate) || 0
  const min = Number(cfg.minimumFee) || 0
  const max = Number(cfg.maximumFee) || DEFAULT_TARIFF.maximumFee

  const raw = Math.round((base + safeDist * rate) * 100) / 100
  const clamped = Math.round(Math.min(max, Math.max(min, raw)) * 100) / 100
  return { raw, clamped }
}

function resolvePresetMeta(cfg: DeliveryFeeConfig): {
  key: string
  label: string
  color: string
} {
  for (const preset of TARIFF_PRESETS) {
    if (
      cfg.baseFee === preset.config.baseFee &&
      cfg.perKmRate === preset.config.perKmRate &&
      cfg.minimumFee === preset.config.minimumFee &&
      cfg.maximumFee === preset.config.maximumFee
    ) {
      return { key: preset.key, label: preset.title, color: preset.tagColor }
    }
  }
  return {
    key: 'custom',
    label: 'Custom',
    color: 'purple',
  }
}

function formatUpdatedAt(iso?: string | null): string | null {
  if (!iso) return null
  const parsed = new Date(iso)
  if (Number.isNaN(parsed.getTime())) return null
  return parsed.toLocaleString('en-LK', {
    month: 'short',
    day: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
  })
}

export function DeliveryTariffPage() {
  const { idToken } = useAuth()
  const { mode } = useThemeMode()
  const isDark = mode === 'dark'
  const qc = useQueryClient()
  const [form] = Form.useForm<DeliveryFeeConfig>()
  const [simDistanceKm, setSimDistanceKm] = useState<number>(2.0)
  const [hasInitializedForm, setHasInitializedForm] = useState(false)

  const query = useQuery({
    queryKey: ['admin', 'delivery-fee-config'],
    queryFn: () => getDeliveryFeeConfig(idToken!),
    enabled: Boolean(idToken),
  })

  const analyticsQuery = useQuery({
    queryKey: ['community-analytics', 30],
    queryFn: () => getCommunityAnalytics(idToken!, 30),
    enabled: Boolean(idToken),
    staleTime: 60_000,
  })

  const liveAvgDistanceKm = useMemo(() => {
    const items = analyticsQuery.data?.deliveryActivity ?? []
    let weightedSum = 0
    let totalOrders = 0
    for (const item of items) {
      if (item.deliveryOrders > 0 && item.averageDistanceKm > 0) {
        weightedSum += item.averageDistanceKm * item.deliveryOrders
        totalOrders += item.deliveryOrders
      }
    }
    if (totalOrders <= 0) return null
    return Math.round((weightedSum / totalOrders) * 10) / 10
  }, [analyticsQuery.data])

  const liveConfig: DeliveryFeeConfig = useMemo(
    () => query.data ?? DEFAULT_TARIFF,
    [query.data],
  )

  useEffect(() => {
    if (query.data && !hasInitializedForm) {
      form.setFieldsValue({
        baseFee: query.data.baseFee,
        perKmRate: query.data.perKmRate,
        minimumFee: query.data.minimumFee,
        maximumFee: query.data.maximumFee,
      })
      setHasInitializedForm(true)
    }
  }, [query.data, hasInitializedForm, form])

  const watchedValues = Form.useWatch([], form)
  const draftConfig: DeliveryFeeConfig = useMemo(
    () => ({
      baseFee: Number(watchedValues?.baseFee ?? liveConfig.baseFee),
      perKmRate: Number(watchedValues?.perKmRate ?? liveConfig.perKmRate),
      minimumFee: Number(watchedValues?.minimumFee ?? liveConfig.minimumFee),
      maximumFee: Number(watchedValues?.maximumFee ?? liveConfig.maximumFee),
    }),
    [watchedValues, liveConfig],
  )

  const isDirty =
    draftConfig.baseFee !== liveConfig.baseFee ||
    draftConfig.perKmRate !== liveConfig.perKmRate ||
    draftConfig.minimumFee !== liveConfig.minimumFee ||
    draftConfig.maximumFee !== liveConfig.maximumFee

  const livePresetMeta = resolvePresetMeta(liveConfig)
  const draftPresetMeta = resolvePresetMeta(draftConfig)

  const simLive = calculateClampedFee(simDistanceKm, liveConfig)
  const simDraft = calculateClampedFee(simDistanceKm, draftConfig)
  const simDelta = Math.round((simDraft.clamped - simLive.clamped) * 100) / 100

  const saveMutation = useMutation({
    mutationFn: (payload: DeliveryFeeConfig) =>
      updateDeliveryFeeConfig(idToken!, payload),
    onSuccess: (updated) => {
      qc.setQueryData(['admin', 'delivery-fee-config'], updated)
      form.setFieldsValue({
        baseFee: updated.baseFee,
        perKmRate: updated.perKmRate,
        minimumFee: updated.minimumFee,
        maximumFee: updated.maximumFee,
      })
      void message.success('Delivery fee policy saved.')
    },
    onError: (err) => {
      const msg =
        err instanceof Error
          ? err.message
          : 'Failed to update delivery fee configuration.'
      void message.error(msg)
    },
  })

  const loadPresetToDraft = (preset: TariffPreset) => {
    form.setFieldsValue({
      baseFee: preset.config.baseFee,
      perKmRate: preset.config.perKmRate,
      minimumFee: preset.config.minimumFee,
      maximumFee: preset.config.maximumFee,
    })
  }

  const resetDraftToLive = () => {
    form.setFieldsValue({
      baseFee: liveConfig.baseFee,
      perKmRate: liveConfig.perKmRate,
      minimumFee: liveConfig.minimumFee,
      maximumFee: liveConfig.maximumFee,
    })
  }

  const handlePublish = async () => {
    try {
      const values = await form.validateFields()
      if (values.minimumFee < values.baseFee) {
        void message.warning(
          'Minimum Fee must be greater than or equal to Base Fee.',
        )
        return
      }
      if (values.maximumFee < values.minimumFee) {
        void message.warning(
          'Maximum Cap must be greater than or equal to Minimum Fee.',
        )
        return
      }
      saveMutation.mutate({
        baseFee: Number(values.baseFee),
        perKmRate: Number(values.perKmRate),
        minimumFee: Number(values.minimumFee),
        maximumFee: Number(values.maximumFee),
        activePreset: draftPresetMeta.key,
      })
    } catch {
      // Inline AntD field validation handles display
    }
  }

  interface ScheduleRow {
    key: number
    km: number
    rawFee: number
    ruleApplied: 'Minimum' | 'Standard' | 'Max Cap'
    liveFee: number
    newFee: number
    delta: number
  }

  const scheduleRows: ScheduleRow[] = useMemo(() => {
    return GEOFENCE_DISTANCES_KM.map((km) => {
      const live = calculateClampedFee(km, liveConfig)
      const draft = calculateClampedFee(km, draftConfig)
      let ruleApplied: 'Minimum' | 'Standard' | 'Max Cap' = 'Standard'
      if (draft.clamped > draft.raw) ruleApplied = 'Minimum'
      else if (draft.clamped < draft.raw) ruleApplied = 'Max Cap'

      return {
        key: km,
        km,
        rawFee: draft.raw,
        ruleApplied,
        liveFee: live.clamped,
        newFee: draft.clamped,
        delta: Math.round((draft.clamped - live.clamped) * 100) / 100,
      }
    })
  }, [liveConfig, draftConfig])

  const columns: ColumnsType<ScheduleRow> = [
    {
      title: 'Distance',
      dataIndex: 'km',
      key: 'km',
      align: 'left',
      width: 130,
      render: (km: number) => (
        <Typography.Text strong className="tabular-nums">
          {km.toFixed(1)} km
        </Typography.Text>
      ),
    },
    {
      title: 'Raw Formula',
      dataIndex: 'rawFee',
      key: 'rawFee',
      align: 'right',
      width: 150,
      render: (rawFee: number) => (
        <Typography.Text type="secondary" className="tabular-nums">
          LKR {rawFee.toFixed(2)}
        </Typography.Text>
      ),
    },
    {
      title: 'Rule Applied',
      dataIndex: 'ruleApplied',
      key: 'ruleApplied',
      align: 'center',
      width: 140,
      render: (rule: ScheduleRow['ruleApplied']) => {
        const color =
          rule === 'Minimum'
            ? 'gold'
            : rule === 'Max Cap'
              ? 'purple'
              : 'default'
        return (
          <Tag color={color} style={{ margin: 0, minWidth: 78, textAlign: 'center' }}>
            {rule}
          </Tag>
        )
      },
    },
    {
      title: 'Current Live Fee',
      dataIndex: 'liveFee',
      key: 'liveFee',
      align: 'right',
      width: 165,
      render: (fee: number) => (
        <Typography.Text className="tabular-nums">
          LKR {fee.toFixed(2)}
        </Typography.Text>
      ),
    },
    {
      title: 'New Fee',
      dataIndex: 'newFee',
      key: 'newFee',
      align: 'right',
      width: 165,
      render: (fee: number) => (
        <Typography.Text
          strong
          className="tabular-nums"
          style={{ color: isDirty ? 'var(--color-primary)' : undefined }}
        >
          LKR {fee.toFixed(2)}
        </Typography.Text>
      ),
    },
    {
      title: 'Change',
      dataIndex: 'delta',
      key: 'delta',
      align: 'right',
      width: 140,
      render: (delta: number) => {
        if (Math.abs(delta) < 0.01) {
          return (
            <Typography.Text type="secondary" className="tabular-nums">
              —
            </Typography.Text>
          )
        }
        const positive = delta > 0
        return (
          <Tag
            color={positive ? 'processing' : 'success'}
            className="tabular-nums"
            style={{ margin: 0 }}
          >
            {positive
              ? `+LKR ${delta.toFixed(2)}`
              : `-LKR ${Math.abs(delta).toFixed(2)}`}
          </Tag>
        )
      },
    },
  ]

  const updatedLabel = formatUpdatedAt(liveConfig.updatedAt)

  return (
    <div>
      {/* 1. Compact Header Card */}
      <Card
        style={{
          marginBottom: 16,
          borderRadius: 14,
          border: isDark
            ? '1px solid rgba(34, 197, 94, 0.25)'
            : '1px solid rgba(22, 101, 52, 0.22)',
          background: isDark
            ? 'linear-gradient(135deg, rgba(22, 101, 52, 0.22) 0%, var(--color-bg-container) 100%)'
            : 'linear-gradient(135deg, rgba(234, 246, 238, 0.9) 0%, #ffffff 100%)',
        }}
      >
        <Row gutter={[16, 12]} align="middle" justify="space-between">
          <Col xs={24} lg={16}>
            <Space align="center" size={12}>
              <div
                style={{
                  width: 42,
                  height: 42,
                  borderRadius: 10,
                  background: '#166534',
                  color: '#fff',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  fontSize: 20,
                  flexShrink: 0,
                }}
              >
                <DollarCircleOutlined />
              </div>
              <div>
                <Space wrap size={8}>
                  <Typography.Title level={4} style={{ margin: 0 }}>
                    Delivery Fee Policy
                  </Typography.Title>
                  <Tag color={livePresetMeta.color} style={{ margin: 0 }}>
                    Active: {livePresetMeta.label}
                  </Tag>
                  {isDirty && (
                    <Badge
                      status="warning"
                      text={
                        <Typography.Text
                          strong
                          style={{ fontSize: 12, color: 'var(--color-accent)' }}
                        >
                          Unsaved Changes
                        </Typography.Text>
                      }
                    />
                  )}
                </Space>
                <Typography.Text
                  type="secondary"
                  style={{ fontSize: 12.5, display: 'block', marginTop: 2 }}
                >
                  Formula: <strong>Base + (Distance × Rate)</strong> &nbsp;•&nbsp;
                  Geofence: 5.0 km
                  {updatedLabel ? ` • Updated: ${updatedLabel}` : ''}
                </Typography.Text>
              </div>
            </Space>
          </Col>
          <Col xs={24} lg={8}>
            <div
              style={{
                display: 'flex',
                justifyContent: 'flex-end',
                flexWrap: 'wrap',
                gap: 8,
              }}
            >
              <Button
                icon={<ReloadOutlined />}
                disabled={!isDirty}
                onClick={resetDraftToLive}
              >
                Discard
              </Button>
              <Button
                type="primary"
                icon={<SaveOutlined />}
                loading={saveMutation.isPending}
                onClick={() => void handlePublish()}
                style={{
                  background: '#166534',
                  borderColor: '#166534',
                  fontWeight: 600,
                }}
              >
                Save &amp; Publish
              </Button>
            </div>
          </Col>
        </Row>
      </Card>

      {/* 2. Live Production KPI Strip */}
      <Row gutter={[14, 14]} style={{ marginBottom: 16 }}>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Base Fee"
              value={liveConfig.baseFee}
              precision={2}
              prefix="LKR "
              valueStyle={{ color: 'var(--color-primary)', fontWeight: 700 }}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Per-km Rate"
              value={liveConfig.perKmRate}
              precision={2}
              prefix="LKR "
              suffix="/ km"
              valueStyle={{ color: '#0284c7', fontWeight: 700 }}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Minimum Fee"
              value={liveConfig.minimumFee}
              precision={2}
              prefix="LKR "
              valueStyle={{ fontWeight: 700 }}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Maximum Cap"
              value={liveConfig.maximumFee}
              precision={2}
              prefix="LKR "
              valueStyle={{ fontWeight: 700 }}
            />
          </Card>
        </Col>
      </Row>

      {/* 3. Slim Preset Selector */}
      <Card
        size="small"
        title={
          <Space>
            <ThunderboltOutlined style={{ color: 'var(--color-primary)' }} />
            <span>Quick Presets</span>
          </Space>
        }
        style={{ marginBottom: 16, borderRadius: 14 }}
      >
        <Row gutter={[12, 12]}>
          {TARIFF_PRESETS.map((preset) => {
            const isDraftMatch = draftPresetMeta.key === preset.key
            const isLiveMatch = livePresetMeta.key === preset.key
            return (
              <Col xs={24} md={8} key={preset.key}>
                <Card
                  size="small"
                  hoverable
                  onClick={() => loadPresetToDraft(preset)}
                  style={{
                    borderRadius: 12,
                    borderColor: isDraftMatch ? '#166534' : undefined,
                    borderWidth: isDraftMatch ? 1.5 : 1,
                    background: isDraftMatch
                      ? 'var(--color-primary-light)'
                      : undefined,
                  }}
                >
                  <div
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                      marginBottom: 6,
                    }}
                  >
                    <Space size={6}>
                      <Typography.Text strong style={{ fontSize: 14 }}>
                        {preset.title}
                      </Typography.Text>
                      <Tag color={preset.tagColor} style={{ margin: 0 }}>
                        {preset.badge}
                      </Tag>
                    </Space>
                    {isDraftMatch ? (
                      <CheckCircleOutlined
                        style={{ color: '#166534', fontSize: 16 }}
                      />
                    ) : isLiveMatch ? (
                      <Tag color="green" style={{ margin: 0 }}>
                        Live
                      </Tag>
                    ) : null}
                  </div>
                  <div
                    className="tabular-nums"
                    style={{
                      fontSize: 12.5,
                      fontWeight: 700,
                      color: 'var(--color-primary)',
                    }}
                  >
                    LKR {preset.config.baseFee} + {preset.config.perKmRate}/km
                    &nbsp;•&nbsp; Min {preset.config.minimumFee} &nbsp;•&nbsp;
                    Max {preset.config.maximumFee}
                  </div>
                </Card>
              </Col>
            )
          })}
        </Row>
      </Card>

      {/* 4. Balanced 50 / 50 Formula & Fee Preview Calculator Row */}
      <Row gutter={[14, 14]} style={{ marginBottom: 16 }}>
        <Col xs={24} lg={12}>
          <Card
            title={
              <Space>
                <ControlOutlined style={{ color: 'var(--color-primary)' }} />
                <span>Tariff Parameters</span>
              </Space>
            }
            extra={
              <Tag color={draftPresetMeta.color} style={{ margin: 0 }}>
                {draftPresetMeta.label}
              </Tag>
            }
            style={{ height: '100%', borderRadius: 14 }}
          >
            <Form
              form={form}
              layout="vertical"
              initialValues={liveConfig}
              onFinish={() => void handlePublish()}
            >
              <Row gutter={12}>
                <Col xs={24} sm={12}>
                  <Form.Item
                    label="Base Fee (LKR)"
                    name="baseFee"
                    tooltip="Fixed starting charge before distance is added."
                    rules={[
                      { required: true, message: 'Required' },
                      {
                        type: 'number',
                        min: 0,
                        max: 500,
                        message: '0 – 500 LKR',
                      },
                    ]}
                  >
                    <InputNumber
                      style={{ width: '100%' }}
                      min={0}
                      max={500}
                      step={5}
                      addonBefore="LKR"
                    />
                  </Form.Item>
                </Col>

                <Col xs={24} sm={12}>
                  <Form.Item
                    label="Per-km Rate (LKR)"
                    name="perKmRate"
                    tooltip="Added per kilometer between Seller and Buyer."
                    rules={[
                      { required: true, message: 'Required' },
                      {
                        type: 'number',
                        min: 0,
                        max: 200,
                        message: '0 – 200 LKR/km',
                      },
                    ]}
                  >
                    <InputNumber
                      style={{ width: '100%' }}
                      min={0}
                      max={200}
                      step={5}
                      addonBefore="LKR"
                      addonAfter="/km"
                    />
                  </Form.Item>
                </Col>

                <Col xs={24} sm={12}>
                  <Form.Item
                    label="Minimum Fee (LKR)"
                    name="minimumFee"
                    tooltip="Lowest fee charged for short neighborhood trips."
                    rules={[
                      { required: true, message: 'Required' },
                      {
                        type: 'number',
                        min: 0,
                        max: 500,
                        message: '0 – 500 LKR',
                      },
                    ]}
                  >
                    <InputNumber
                      style={{ width: '100%' }}
                      min={0}
                      max={500}
                      step={5}
                      addonBefore="LKR"
                    />
                  </Form.Item>
                </Col>

                <Col xs={24} sm={12}>
                  <Form.Item
                    label="Maximum Cap (LKR)"
                    name="maximumFee"
                    tooltip="Highest delivery fee allowed (up to LKR 1,000)."
                    rules={[
                      { required: true, message: 'Required' },
                      {
                        type: 'number',
                        min: 50,
                        max: 1000,
                        message: '50 – 1,000 LKR',
                      },
                    ]}
                  >
                    <InputNumber
                      style={{ width: '100%' }}
                      min={50}
                      max={1000}
                      step={10}
                      addonBefore="LKR"
                    />
                  </Form.Item>
                </Col>
              </Row>

              <Divider style={{ margin: '6px 0 14px' }} />

              <div
                style={{
                  display: 'flex',
                  justifyContent: 'space-between',
                  flexWrap: 'wrap',
                  gap: 8,
                }}
              >
                <Button
                  icon={<ReloadOutlined />}
                  onClick={() => loadPresetToDraft(TARIFF_PRESETS[0])}
                >
                  Reset Defaults
                </Button>
                <Button
                  type="primary"
                  htmlType="submit"
                  icon={<CheckCircleOutlined />}
                  loading={saveMutation.isPending}
                  style={{ background: '#166534', borderColor: '#166534' }}
                >
                  Save &amp; Publish
                </Button>
              </div>
            </Form>
          </Card>
        </Col>

        <Col xs={24} lg={12}>
          <Card
            title={
              <Space>
                <ExperimentOutlined style={{ color: 'var(--color-primary)' }} />
                <span>Fee Preview Calculator</span>
              </Space>
            }
            extra={
              <Space size={6}>
                <EnvironmentOutlined style={{ color: 'var(--color-primary)' }} />
                <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                  0.2 – 5.0 km
                </Typography.Text>
              </Space>
            }
            style={{ height: '100%', borderRadius: 14 }}
          >
            <div
              style={{
                padding: 16,
                borderRadius: 12,
                background: 'var(--color-primary-light)',
                border: '1px solid rgba(22, 101, 52, 0.22)',
                marginBottom: 18,
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'center',
                gap: 12,
              }}
            >
              <div>
                <Typography.Text
                  type="secondary"
                  style={{ fontSize: 11, fontWeight: 700, display: 'block' }}
                >
                  ESTIMATED DELIVERY FEE
                </Typography.Text>
                <Typography.Text
                  className="tabular-nums"
                  style={{ fontSize: 12.5, display: 'block', marginTop: 4 }}
                >
                  {draftConfig.baseFee} + ({simDistanceKm.toFixed(1)} km ×{' '}
                  {draftConfig.perKmRate}) = LKR {simDraft.raw.toFixed(2)}
                </Typography.Text>
              </div>
              <div style={{ textAlign: 'right' }}>
                <div
                  className="tabular-nums"
                  style={{
                    fontSize: 26,
                    fontWeight: 800,
                    color: 'var(--color-primary)',
                    lineHeight: 1.2,
                  }}
                >
                  LKR {simDraft.clamped.toFixed(2)}
                </div>
                <div style={{ marginTop: 4 }}>
                  {isDirty ? (
                    <Space size={4}>
                      <Typography.Text
                        type="secondary"
                        className="tabular-nums"
                        style={{ fontSize: 11.5 }}
                      >
                        Live: LKR {simLive.clamped.toFixed(2)}
                      </Typography.Text>
                      <SwapRightOutlined style={{ fontSize: 11 }} />
                      <Tag
                        color={simDelta >= 0 ? 'processing' : 'success'}
                        className="tabular-nums"
                        style={{ margin: 0, fontSize: 11 }}
                      >
                        {simDelta >= 0
                          ? `+LKR ${simDelta.toFixed(2)}`
                          : `-LKR ${Math.abs(simDelta).toFixed(2)}`}
                      </Tag>
                    </Space>
                  ) : (
                    <Tag
                      icon={<CarOutlined />}
                      color="success"
                      style={{ margin: 0, fontSize: 11 }}
                    >
                      Driver COD Payout
                    </Tag>
                  )}
                </div>
              </div>
            </div>

            <div
              style={{
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'center',
                marginBottom: 4,
              }}
            >
              <Typography.Text strong style={{ fontSize: 13 }}>
                Test Distance
              </Typography.Text>
              <Tag
                color="green"
                className="tabular-nums"
                style={{ margin: 0, fontWeight: 700 }}
              >
                {simDistanceKm.toFixed(1)} km
              </Tag>
            </div>
            <Slider
              min={0.2}
              max={5.0}
              step={0.1}
              value={simDistanceKm}
              onChange={(val) => setSimDistanceKm(val)}
              marks={{
                0.5: '0.5 km',
                1.0: '1.0 km',
                2.0: '2.0 km',
                3.5: '3.5 km',
                5.0: '5.0 km',
              }}
            />
          </Card>
        </Col>
      </Row>

      {/* 5. Full-Width Strictly Aligned Distance Fee Schedule Table */}
      <Card
        title={
          <Space>
            <EnvironmentOutlined style={{ color: 'var(--color-primary)' }} />
            <span>Distance Fee Schedule</span>
          </Space>
        }
        extra={
          liveAvgDistanceKm !== null ? (
            <Tag color="blue" className="tabular-nums" style={{ margin: 0 }}>
              Live Avg Order Distance: {liveAvgDistanceKm.toFixed(1)} km
            </Tag>
          ) : (
            <Tag style={{ margin: 0 }}>5.0 km Geofence</Tag>
          )
        }
        style={{ borderRadius: 14 }}
      >
        <Table<ScheduleRow>
          size="middle"
          pagination={false}
          columns={columns}
          dataSource={scheduleRows}
          rowKey="key"
          scroll={{ x: 760 }}
        />
      </Card>
    </div>
  )
}
