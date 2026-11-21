import {
  CalculatorOutlined,
  CarOutlined,
  CheckCircleOutlined,
  DollarCircleOutlined,
  EnvironmentOutlined,
  ReloadOutlined,
  SafetyCertificateOutlined,
  SettingOutlined,
  ThunderboltOutlined,
} from '@ant-design/icons'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import {
  Alert,
  Button,
  Card,
  Col,
  Divider,
  Form,
  InputNumber,
  Modal,
  Row,
  Slider,
  Space,
  Tag,
  Typography,
  message,
} from 'antd'
import { useEffect, useMemo, useState } from 'react'
import {
  getDeliveryFeeConfig,
  updateDeliveryFeeConfig,
} from '../api/admin'
import type { DeliveryFeeConfig } from '../api/types'
import { useAuth } from '../auth/AuthContext'

interface TariffPreset {
  key: string
  title: string
  badge: string
  tagColor: string
  description: string
  config: DeliveryFeeConfig
}

const TARIFF_PRESETS: TariffPreset[] = [
  {
    key: 'standard',
    title: 'Standard Community Tariff',
    badge: 'Thesis Default',
    tagColor: 'success',
    description:
        'Balanced hyperlocal neighborhood tariff (LKR 40 base + LKR 30/km, min LKR 60, max LKR 500).',
    config: {
      baseFee: 40,
      perKmRate: 30,
      minimumFee: 60,
      maximumFee: 500,
      activePreset: 'standard',
    },
  },
  {
    key: 'fuel_boost',
    title: 'Rider Fuel & Rain Incentive',
    badge: 'Driver Supply Boost',
    tagColor: 'processing',
    description:
        'Higher rider payout to boost driver acceptance during peak demand, fuel hikes, or rainy weather.',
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
    title: 'Harvest Surplus Rescue Promo',
    badge: 'Low Buyer Friction',
    tagColor: 'gold',
    description:
        'Reduced delivery tariff to accelerate community clearance of near-expiry home-garden surplus.',
    config: {
      baseFee: 20,
      perKmRate: 20,
      minimumFee: 40,
      maximumFee: 250,
      activePreset: 'harvest_promo',
    },
  },
]

const SAMPLE_DISTANCES = [
  { km: 1.0, label: '1.0 km (Immediate Neighbor)' },
  { km: 2.1, label: '2.1 km (Thorayaya → Town)' },
  { km: 3.5, label: '3.5 km (Cross-Community)' },
  { km: 5.0, label: '5.0 km (Max Geofence)' },
]

export function calculateClampedFee(
  distanceKm: number,
  cfg: DeliveryFeeConfig,
): { raw: number; clamped: number } {
  const safeDist = Math.max(0, Number(distanceKm) || 0)
  const base = Number(cfg.baseFee) || 0
  const rate = Number(cfg.perKmRate) || 0
  const min = Number(cfg.minimumFee) || 0
  const max = Number(cfg.maximumFee) || 500

  const raw = Math.round((base + safeDist * rate) * 100) / 100
  const clamped = Math.round(Math.min(max, Math.max(min, raw)) * 100) / 100
  return { raw, clamped }
}

function resolvePresetMeta(cfg: DeliveryFeeConfig): {
  key: string
  label: string
  color: string
} {
  for (const p of TARIFF_PRESETS) {
    if (
      cfg.baseFee === p.config.baseFee &&
      cfg.perKmRate === p.config.perKmRate &&
      cfg.minimumFee === p.config.minimumFee &&
      cfg.maximumFee === p.config.maximumFee
    ) {
      return { key: p.key, label: p.title, color: p.tagColor }
    }
  }
  return {
    key: 'custom',
    label: 'Custom Governance Tariff',
    color: 'purple',
  }
}

export function DeliveryFeePolicyCard() {
  const { idToken } = useAuth()
  const qc = useQueryClient()
  const [modalOpen, setModalOpen] = useState(false)
  const [simDistanceKm, setSimDistanceKm] = useState<number>(2.1)
  const [form] = Form.useForm<DeliveryFeeConfig>()

  const query = useQuery({
    queryKey: ['admin', 'delivery-fee-config'],
    queryFn: () => getDeliveryFeeConfig(idToken!),
    enabled: Boolean(idToken),
  })

  const currentConfig: DeliveryFeeConfig = useMemo(
    () =>
      query.data ?? {
        baseFee: 40,
        perKmRate: 30,
        minimumFee: 60,
        maximumFee: 500,
        activePreset: 'standard',
      },
    [query.data],
  )

  const watchedValues = Form.useWatch([], form)
  const previewConfig: DeliveryFeeConfig = useMemo(
    () => ({
      baseFee: Number(watchedValues?.baseFee ?? currentConfig.baseFee ?? 40),
      perKmRate: Number(
        watchedValues?.perKmRate ?? currentConfig.perKmRate ?? 30,
      ),
      minimumFee: Number(
        watchedValues?.minimumFee ?? currentConfig.minimumFee ?? 60,
      ),
      maximumFee: Number(
        watchedValues?.maximumFee ?? currentConfig.maximumFee ?? 500,
      ),
    }),
    [watchedValues, currentConfig],
  )

  useEffect(() => {
    if (modalOpen) {
      form.setFieldsValue({
        baseFee: currentConfig.baseFee,
        perKmRate: currentConfig.perKmRate,
        minimumFee: currentConfig.minimumFee,
        maximumFee: currentConfig.maximumFee,
      })
    }
  }, [modalOpen, currentConfig, form])

  const saveMutation = useMutation({
    mutationFn: (payload: DeliveryFeeConfig) =>
      updateDeliveryFeeConfig(idToken!, payload),
    onSuccess: (updated) => {
      qc.setQueryData(['admin', 'delivery-fee-config'], updated)
      void message.success(
        'Delivery fee policy updated. Mobile checkout previews now use this tariff.',
      )
      setModalOpen(false)
    },
    onError: (err) => {
      const msg =
        err instanceof Error
          ? err.message
          : 'Failed to update delivery fee configuration.'
      void message.error(msg)
    },
  })

  const activePresetMeta = resolvePresetMeta(currentConfig)
  const previewPresetMeta = resolvePresetMeta(previewConfig)
  const liveSim = calculateClampedFee(simDistanceKm, previewConfig)

  const applyPreset = (preset: TariffPreset) => {
    form.setFieldsValue({
      baseFee: preset.config.baseFee,
      perKmRate: preset.config.perKmRate,
      minimumFee: preset.config.minimumFee,
      maximumFee: preset.config.maximumFee,
    })
  }

  const handleSave = async () => {
    try {
      const values = await form.validateFields()
      if (values.minimumFee < values.baseFee) {
        void message.warning(
          'Minimum floor must be greater than or equal to the Base Dispatch Fee.',
        )
        return
      }
      if (values.maximumFee < values.minimumFee) {
        void message.warning(
          'Maximum cap must be greater than or equal to the Minimum Floor.',
        )
        return
      }
      saveMutation.mutate({
        baseFee: Number(values.baseFee),
        perKmRate: Number(values.perKmRate),
        minimumFee: Number(values.minimumFee),
        maximumFee: Number(values.maximumFee),
        activePreset: previewPresetMeta.key,
      })
    } catch {
      // Form validation failed
    }
  }

  return (
    <>
      <Card
        size="small"
        style={{
          marginBottom: 16,
          borderRadius: 14,
          border: '1px solid rgba(22, 101, 52, 0.22)',
          background:
            'linear-gradient(135deg, rgba(240, 253, 244, 0.75) 0%, rgba(255, 255, 255, 0.98) 100%)',
        }}
      >
        <Row gutter={[16, 12]} align="middle" justify="space-between">
          <Col xs={24} lg={11}>
            <Space align="start" size={12}>
              <div
                style={{
                  width: 38,
                  height: 38,
                  borderRadius: 10,
                  background: 'rgba(22, 101, 52, 0.12)',
                  color: '#166534',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  fontSize: 18,
                  flexShrink: 0,
                }}
              >
                <DollarCircleOutlined />
              </div>
              <div>
                <Space wrap size={8}>
                  <Typography.Text strong style={{ fontSize: 14 }}>
                    Delivery Fee &amp; Logistics Tariff Policy
                  </Typography.Text>
                  <Tag color={activePresetMeta.color} style={{ margin: 0 }}>
                    {activePresetMeta.label}
                  </Tag>
                </Space>
                <div style={{ fontSize: 12, color: '#475569', marginTop: 2 }}>
                  Formula:{' '}
                  <Typography.Text strong>
                    LKR {currentConfig.baseFee} base + LKR{' '}
                    {currentConfig.perKmRate}/km
                  </Typography.Text>{' '}
                  (Floor: LKR {currentConfig.minimumFee} • Cap: LKR{' '}
                  {currentConfig.maximumFee} within 5 km geofence)
                </div>
              </div>
            </Space>
          </Col>

          <Col xs={24} lg={13}>
            <div
              style={{
                display: 'flex',
                flexWrap: 'wrap',
                alignItems: 'center',
                justifyContent: 'flex-end',
                gap: 8,
              }}
            >
              {SAMPLE_DISTANCES.map((s) => {
                const fee = calculateClampedFee(s.km, currentConfig).clamped
                return (
                  <Tag
                    key={s.km}
                    icon={<EnvironmentOutlined />}
                    style={{
                      margin: 0,
                      padding: '3px 9px',
                      borderRadius: 8,
                      fontWeight: 600,
                    }}
                  >
                    {s.km.toFixed(1)} km: LKR {fee}
                  </Tag>
                )
              })}
              <Button
                type="primary"
                icon={<SettingOutlined />}
                onClick={() => setModalOpen(true)}
                style={{
                  background: '#166534',
                  borderColor: '#166534',
                  fontWeight: 600,
                }}
              >
                Configure Tariff
              </Button>
            </div>
          </Col>
        </Row>
      </Card>

      <Modal
        open={modalOpen}
        onCancel={() => setModalOpen(false)}
        width={760}
        title={
          <Space>
            <CalculatorOutlined style={{ color: '#166534' }} />
            <span>Delivery Fee &amp; Hyperlocal Logistics Tariff Governance</span>
            <Tag color={previewPresetMeta.color}>{previewPresetMeta.label}</Tag>
          </Space>
        }
        footer={
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              flexWrap: 'wrap',
              gap: 8,
            }}
          >
            <Button
              icon={<ReloadOutlined />}
              onClick={() => applyPreset(TARIFF_PRESETS[0])}
            >
              Reset to Thesis Defaults (40 / 30 / 60 / 500)
            </Button>
            <Space>
              <Button onClick={() => setModalOpen(false)}>Cancel</Button>
              <Button
                type="primary"
                icon={<CheckCircleOutlined />}
                loading={saveMutation.isPending}
                onClick={() => void handleSave()}
                style={{ background: '#166534', borderColor: '#166534' }}
              >
                Save Tariff Policy
              </Button>
            </Space>
          </div>
        }
      >
        <Alert
          type="info"
          showIcon
          icon={<SafetyCertificateOutlined />}
          style={{ marginBottom: 16, borderRadius: 10 }}
          message="Deterministic Distance-Based Tariff Formula (Enforced Across <= 5 km Geofence)"
          description="DeliveryFee = clamp(BaseFee + DistanceKm × PerKmRate, MinimumFee, MaximumFee). Saving immediately updates mobile checkout fee previews while preserving historical fees on already-placed orders."
        />

        {/* 1. One-Click Governance Presets */}
        <Typography.Text
          strong
          style={{
            fontSize: 12,
            textTransform: 'uppercase',
            letterSpacing: 0.5,
            color: '#475569',
          }}
        >
          1. One-Click Governance Tariff Presets
        </Typography.Text>
        <Row gutter={[10, 10]} style={{ marginTop: 8, marginBottom: 18 }}>
          {TARIFF_PRESETS.map((preset) => {
            const isSelected = previewPresetMeta.key === preset.key
            return (
              <Col xs={24} md={8} key={preset.key}>
                <Card
                  size="small"
                  hoverable
                  onClick={() => applyPreset(preset)}
                  style={{
                    height: '100%',
                    borderRadius: 12,
                    borderColor: isSelected ? '#166534' : undefined,
                    background: isSelected
                        ? 'rgba(22, 101, 52, 0.06)'
                        : undefined,
                  }}
                >
                  <div
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                      marginBottom: 4,
                    }}
                  >
                    <Tag color={preset.tagColor} style={{ margin: 0 }}>
                      {preset.badge}
                    </Tag>
                    {isSelected && (
                      <CheckCircleOutlined style={{ color: '#166534' }} />
                    )}
                  </div>
                  <div style={{ fontWeight: 700, fontSize: 13, marginBottom: 4 }}>
                    {preset.title}
                  </div>
                  <div
                    style={{
                      fontSize: 11.5,
                      color: '#64748b',
                      lineHeight: 1.4,
                      marginBottom: 6,
                    }}
                  >
                    {preset.description}
                  </div>
                  <div style={{ fontSize: 11.5, fontWeight: 700, color: '#166534' }}>
                    LKR {preset.config.baseFee} + {preset.config.perKmRate}/km
                    (Min {preset.config.minimumFee}, Max{' '}
                    {preset.config.maximumFee})
                  </div>
                </Card>
              </Col>
            )
          })}
        </Row>

        {/* 2. Formula Parameter Inputs */}
        <Typography.Text
          strong
          style={{
            fontSize: 12,
            textTransform: 'uppercase',
            letterSpacing: 0.5,
            color: '#475569',
          }}
        >
          2. Customize Tariff Parameters (LKR)
        </Typography.Text>
        <Form
          form={form}
          layout="vertical"
          style={{ marginTop: 8 }}
          initialValues={currentConfig}
        >
          <Row gutter={12}>
            <Col xs={12} md={6}>
              <Form.Item
                label="Base Dispatch Fee"
                name="baseFee"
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
                  addonBefore="LKR"
                  min={0}
                  max={500}
                  step={5}
                  style={{ width: '100%' }}
                />
              </Form.Item>
            </Col>
            <Col xs={12} md={6}>
              <Form.Item
                label="Per-Kilometre Rate"
                name="perKmRate"
                rules={[
                  { required: true, message: 'Required' },
                  {
                    type: 'number',
                    min: 0,
                    max: 250,
                    message: '0 – 250 LKR/km',
                  },
                ]}
              >
                <InputNumber
                  addonBefore="LKR"
                  addonAfter="/km"
                  min={0}
                  max={250}
                  step={5}
                  style={{ width: '100%' }}
                />
              </Form.Item>
            </Col>
            <Col xs={12} md={6}>
              <Form.Item
                label="Minimum Rider Floor"
                name="minimumFee"
                rules={[
                  { required: true, message: 'Required' },
                  {
                    type: 'number',
                    min: 0,
                    max: 1000,
                    message: '0 – 1,000 LKR',
                  },
                ]}
              >
                <InputNumber
                  addonBefore="LKR"
                  min={0}
                  max={1000}
                  step={10}
                  style={{ width: '100%' }}
                />
              </Form.Item>
            </Col>
            <Col xs={12} md={6}>
              <Form.Item
                label="Maximum Buyer Cap"
                name="maximumFee"
                rules={[
                  { required: true, message: 'Required' },
                  {
                    type: 'number',
                    min: 20,
                    max: 1000,
                    message: 'Max 1,000 LKR',
                  },
                ]}
              >
                <InputNumber
                  addonBefore="LKR"
                  min={20}
                  max={1000}
                  step={25}
                  style={{ width: '100%' }}
                />
              </Form.Item>
            </Col>
          </Row>
        </Form>

        <Divider style={{ margin: '6px 0 14px' }} />

        {/* 3. Live 0.5 – 5.0 km Interactive Simulator */}
        <Typography.Text
          strong
          style={{
            fontSize: 12,
            textTransform: 'uppercase',
            letterSpacing: 0.5,
            color: '#475569',
          }}
        >
          3. Live 5 km Geofence Fee Simulator (Buyer Checkout &amp; Driver Payout Preview)
        </Typography.Text>

        <Card
          size="small"
          style={{
            marginTop: 8,
            borderRadius: 12,
            background: '#f8fafc',
          }}
        >
          <Row gutter={[16, 12]} align="middle">
            <Col xs={24} md={14}>
              <div
                style={{
                  display: 'flex',
                  justifyContent: 'space-between',
                  fontSize: 12.5,
                  fontWeight: 600,
                }}
              >
                <span>
                  <CarOutlined /> Simulated Haversine Distance:{' '}
                  <strong>{simDistanceKm.toFixed(1)} km</strong>
                </span>
                <span style={{ color: '#64748b' }}>Max 5.0 km Limit</span>
              </div>
              <Slider
                min={0.5}
                max={5.0}
                step={0.1}
                value={simDistanceKm}
                onChange={(val) => setSimDistanceKm(val)}
                marks={{
                  0.5: '0.5km',
                  2.1: '2.1km (Demo)',
                  3.5: '3.5km',
                  5.0: '5.0km',
                }}
              />
            </Col>
            <Col xs={24} md={10}>
              <div
                style={{
                  padding: '10px 14px',
                  borderRadius: 10,
                  background: '#ffffff',
                  border: '1px solid #e2e8f0',
                }}
              >
                <div style={{ fontSize: 11.5, color: '#64748b' }}>
                  Raw: LKR {previewConfig.baseFee} + ({simDistanceKm.toFixed(1)} ×{' '}
                  {previewConfig.perKmRate}) = LKR {liveSim.raw.toFixed(2)}
                </div>
                <div
                  style={{
                    fontSize: 18,
                    fontWeight: 800,
                    color: '#166534',
                    marginTop: 2,
                  }}
                >
                  <ThunderboltOutlined /> Charged Fee: LKR{' '}
                  {liveSim.clamped.toFixed(2)}
                </div>
              </div>
            </Col>
          </Row>

          <Row gutter={[10, 10]} style={{ marginTop: 10 }}>
            {SAMPLE_DISTANCES.map((item) => {
              const res = calculateClampedFee(item.km, previewConfig)
              return (
                <Col xs={12} md={6} key={item.km}>
                  <div
                    style={{
                      padding: '8px 10px',
                      borderRadius: 10,
                      background: '#ffffff',
                      border: '1px solid #e2e8f0',
                    }}
                  >
                    <div
                      style={{
                        fontSize: 11,
                        color: '#64748b',
                        fontWeight: 600,
                      }}
                    >
                      {item.label}
                    </div>
                    <div
                      style={{
                        fontSize: 15,
                        fontWeight: 800,
                        color: '#0f172a',
                        marginTop: 2,
                      }}
                    >
                      LKR {res.clamped.toFixed(2)}
                    </div>
                  </div>
                </Col>
              )
            })}
          </Row>
        </Card>
      </Modal>
    </>
  )
}
