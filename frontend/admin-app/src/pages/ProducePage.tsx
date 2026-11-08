import {
  DeleteOutlined,
  DownloadOutlined,
  EditOutlined,
  EyeOutlined,
  FireOutlined,
  ReloadOutlined,
  SearchOutlined,
  StarFilled,
} from '@ant-design/icons'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import {
  Alert,
  Button,
  Card,
  Col,
  Descriptions,
  Drawer,
  Empty,
  Form,
  Image,
  Input,
  InputNumber,
  Modal,
  Popconfirm,
  Row,
  Select,
  Space,
  Statistic,
  Switch,
  Table,
  Tag,
  Typography,
  message,
} from 'antd'
import { useMemo, useState } from 'react'
import {
  deleteProduceAsAdmin,
  getAdminProduce,
  updateProduce,
} from '../api/produce'
import { resolveMediaUrl } from '../api/resolveUrl'
import type {
  AdminProduceItem,
  ProduceCategory,
  ProduceVisibilityStatus,
  UnitType,
  UpdateProduceRequest,
} from '../api/types'
import { uploadImage } from '../api/uploads'
import { useAuth } from '../auth/AuthContext'
import { exportCsv } from '../utils/exportCsv'

const categoryOptions: { label: string; value: ProduceCategory }[] = [
  { label: 'Vegetables', value: 0 },
  { label: 'Fruits', value: 1 },
  { label: 'Dairy', value: 2 },
  { label: 'Bakery', value: 3 },
]

const unitOptions: { label: string; value: UnitType }[] = [
  { label: 'Kg', value: 0 },
  { label: 'g', value: 1 },
  { label: 'Litre', value: 2 },
  { label: 'ml', value: 3 },
  { label: 'Piece', value: 4 },
  { label: 'Pack', value: 5 },
]

const visibilityOptions: { label: string; value: ProduceVisibilityStatus }[] = [
  { label: 'Draft', value: 0 },
  { label: 'Published', value: 1 },
  { label: 'Out of Stock', value: 2 },
  { label: 'Unpublished', value: 3 },
]

type StatusFilter =
  | 'all'
  | 'active'
  | 'near-expiry'
  | 'out-of-stock'
  | 'expired'
  | 'draft'
  | 'unpublished'

function formatLkr(value: number): string {
  return `LKR ${Number(value || 0).toLocaleString('en-LK', {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  })}`
}

function getExpiryBadge(expiryDate: string, isExpired: boolean) {
  const expiryMs = Date.parse(expiryDate)
  if (Number.isNaN(expiryMs)) return <Tag>-</Tag>
  const diffMs = expiryMs - Date.now()
  if (isExpired || diffMs <= 0) {
    return <Tag color="error">Expired</Tag>
  }
  const daysLeft = Math.ceil(diffMs / (1000 * 60 * 60 * 24))
  if (daysLeft <= 1) {
    return (
      <Tag color="volcano" icon={<FireOutlined />}>
        1d left
      </Tag>
    )
  }
  if (daysLeft === 2) {
    return (
      <Tag color="warning" icon={<FireOutlined />}>
        2d left
      </Tag>
    )
  }
  return <Tag color="success">{daysLeft}d left</Tag>
}

function getListingStatusTag(item: AdminProduceItem) {
  if (item.isExpired) return <Tag color="error">Expired</Tag>
  if (item.visibilityStatus === 2 || item.stockQuantity <= 0) {
    return <Tag color="volcano">Out of Stock</Tag>
  }
  if (item.visibilityStatus === 0) return <Tag color="default">Draft</Tag>
  if (item.visibilityStatus === 3) return <Tag color="default">Unpublished</Tag>
  if (item.discountPercent > 0) {
    return <Tag color="gold">Rescue Active (-{item.discountPercent}%)</Tag>
  }
  return <Tag color="success">Published Active</Tag>
}

export function ProducePage() {
  const { idToken } = useAuth()
  const qc = useQueryClient()

  const [search, setSearch] = useState('')
  const [categoryFilter, setCategoryFilter] = useState<'all' | ProduceCategory>('all')
  const [statusFilter, setStatusFilter] = useState<StatusFilter>('all')
  const [selectedId, setSelectedId] = useState<string | null>(null)
  const [editing, setEditing] = useState<AdminProduceItem | null>(null)
  const [deletingId, setDeletingId] = useState<string | null>(null)
  const [uploadingMainImage, setUploadingMainImage] = useState(false)
  const [form] = Form.useForm<UpdateProduceRequest & { galleryCsv?: string }>()

  const produceQuery = useQuery({
    queryKey: ['admin-produce'],
    queryFn: () => getAdminProduce(idToken!),
    enabled: Boolean(idToken),
  })

  const data = useMemo(() => produceQuery.data ?? [], [produceQuery.data])

  const selected = useMemo(
    () => data.find((p) => p.id === selectedId) ?? null,
    [data, selectedId],
  )

  const deleteMutation = useMutation({
    mutationFn: async (id: string) => {
      setDeletingId(id)
      await deleteProduceAsAdmin(idToken!, id)
    },
    onSuccess: async (_, deletedId) => {
      message.success('Produce listing removed from marketplace')
      if (selectedId === deletedId) {
        setSelectedId(null)
      }
      await Promise.all([
        qc.invalidateQueries({ queryKey: ['admin-produce'] }),
        qc.invalidateQueries({ queryKey: ['dashboard-summary'] }),
      ])
    },
    onError: (err: unknown) => {
      const msg =
        (err as { response?: { data?: { message?: string } } })?.response?.data
          ?.message ??
        (err instanceof Error ? err.message : 'Failed to remove produce listing')
      message.error(msg)
    },
    onSettled: () => setDeletingId(null),
  })

  const updateMutation = useMutation({
    mutationFn: ({ id, req }: { id: string; req: UpdateProduceRequest }) =>
      updateProduce(idToken!, id, req),
    onSuccess: async () => {
      message.success('Produce listing updated')
      setEditing(null)
      await Promise.all([
        qc.invalidateQueries({ queryKey: ['admin-produce'] }),
        qc.invalidateQueries({ queryKey: ['dashboard-summary'] }),
      ])
    },
    onError: (err: unknown) => {
      const msg =
        (err as { response?: { data?: { message?: string } } })?.response?.data
          ?.message ??
        (err instanceof Error ? err.message : 'Failed to update produce listing')
      message.error(msg)
    },
  })

  const stats = useMemo(() => {
    const active = data.filter(
      (p) => p.visibilityStatus === 1 && !p.isExpired && p.stockQuantity > 0,
    ).length
    const rescueDeals = data.filter(
      (p) =>
        p.visibilityStatus === 1 &&
        !p.isExpired &&
        p.stockQuantity > 0 &&
        p.discountPercent > 0,
    ).length
    const outOrExpired = data.filter(
      (p) => p.isExpired || p.visibilityStatus === 2 || p.stockQuantity <= 0,
    ).length
    return {
      total: data.length,
      active,
      rescueDeals,
      outOrExpired,
    }
  }, [data])

  const filteredData = useMemo(() => {
    const q = search.trim().toLowerCase()
    return data.filter((p) => {
      if (categoryFilter !== 'all' && p.category !== categoryFilter) return false

      if (statusFilter === 'active') {
        if (!(p.visibilityStatus === 1 && !p.isExpired && p.stockQuantity > 0)) {
          return false
        }
      } else if (statusFilter === 'near-expiry') {
        if (
          !(
            p.visibilityStatus === 1 &&
            !p.isExpired &&
            p.stockQuantity > 0 &&
            p.discountPercent > 0
          )
        ) {
          return false
        }
      } else if (statusFilter === 'out-of-stock') {
        if (!(p.visibilityStatus === 2 || p.stockQuantity <= 0)) return false
      } else if (statusFilter === 'expired') {
        if (!p.isExpired) return false
      } else if (statusFilter === 'draft') {
        if (p.visibilityStatus !== 0) return false
      } else if (statusFilter === 'unpublished') {
        if (p.visibilityStatus !== 3) return false
      }

      if (q) {
        const haystack = [
          p.title,
          p.subType,
          p.sellerStoreName,
          p.sellerCity,
          p.description,
        ]
          .filter(Boolean)
          .join(' ')
          .toLowerCase()
        if (!haystack.includes(q)) return false
      }

      return true
    })
  }, [data, categoryFilter, statusFilter, search])

  const openEdit = (p: AdminProduceItem) => {
    setEditing(p)
    form.setFieldsValue({
      title: p.title,
      description: p.description,
      category: p.category,
      subType: p.subType ?? undefined,
      price: p.price,
      unit: p.unit,
      stockQuantity: p.stockQuantity,
      expiryDate: p.expiryDate,
      harvestDate: p.harvestDate ?? undefined,
      isOrganic: p.isOrganic,
      mainImageUrl: p.mainImageUrl,
      visibilityStatus: p.visibilityStatus,
      galleryCsv: (p.galleryImageUrls ?? []).join(', '),
    })
  }

  const onPickMainImage = async (file?: File) => {
    if (!file || !editing || !idToken) return
    setUploadingMainImage(true)
    try {
      const url = await uploadImage(idToken, file, 'product')
      form.setFieldValue('mainImageUrl', url)
      message.success('Main image uploaded')
    } catch (error) {
      const msg =
        error instanceof Error ? error.message : 'Failed to upload main image'
      message.error(msg)
    } finally {
      setUploadingMainImage(false)
    }
  }

  const handleExportCsv = () => {
    exportCsv(
      `surplify-produce-${statusFilter}.csv`,
      filteredData.map((p) => ({
        ProduceId: p.id,
        Title: p.title,
        Category: categoryOptions.find((x) => x.value === p.category)?.label ?? p.category,
        SellerStore: p.sellerStoreName,
        SellerCity: p.sellerCity,
        BasePriceLkr: p.price,
        EffectivePriceLkr: p.effectivePrice,
        DiscountPercent: p.discountPercent,
        StockQuantity: p.stockQuantity,
        Unit: unitOptions.find((x) => x.value === p.unit)?.label ?? p.unit,
        IsOrganic: p.isOrganic ? 'Yes' : 'No',
        IsExpired: p.isExpired ? 'Yes' : 'No',
        ExpiryDate: p.expiryDate,
        AverageRating: p.averageRating,
        ReviewCount: p.reviewCount,
      })),
    )
  }

  return (
    <div>
      {/* KPI Strip */}
      <Row gutter={[14, 14]} style={{ marginBottom: 16 }}>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic title="Total Catalog Listings" value={stats.total} />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Active Published"
              value={stats.active}
              valueStyle={{ color: '#16a34a' }}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Near-Expiry Rescue Deals"
              value={stats.rescueDeals}
              valueStyle={{ color: '#d97706' }}
              prefix={<FireOutlined />}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Out of Stock / Expired"
              value={stats.outOrExpired}
              valueStyle={{
                color: stats.outOrExpired > 0 ? '#dc2626' : undefined,
              }}
            />
          </Card>
        </Col>
      </Row>

      {produceQuery.isError && (
        <Alert
          type="error"
          showIcon
          style={{ marginBottom: 16 }}
          message="Failed to load produce catalog"
          description={
            produceQuery.error instanceof Error
              ? produceQuery.error.message
              : 'Unable to reach /api/admin/produce.'
          }
          action={
            <Button size="small" danger onClick={() => void produceQuery.refetch()}>
              Retry
            </Button>
          }
        />
      )}

      <Card styles={{ body: { padding: 18 } }}>
        {/* Filter Toolbar */}
        <div
          style={{
            display: 'flex',
            justifyContent: 'space-between',
            alignItems: 'center',
            flexWrap: 'wrap',
            gap: 12,
            marginBottom: 16,
          }}
        >
          <Space wrap>
            <Input
              allowClear
              prefix={<SearchOutlined style={{ color: 'var(--color-text-muted)' }} />}
              placeholder="Search title, seller store, or city..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              style={{ width: 260 }}
            />
            <Select<'all' | ProduceCategory>
              value={categoryFilter}
              onChange={setCategoryFilter}
              style={{ width: 155 }}
              options={[
                { label: 'All Categories', value: 'all' },
                ...categoryOptions,
              ]}
            />
            <Select<StatusFilter>
              value={statusFilter}
              onChange={setStatusFilter}
              style={{ width: 190 }}
              options={[
                { label: 'All Statuses', value: 'all' },
                { label: 'Active Published', value: 'active' },
                { label: 'Near-Expiry Discount', value: 'near-expiry' },
                { label: 'Out of Stock', value: 'out-of-stock' },
                { label: 'Expired', value: 'expired' },
                { label: 'Draft', value: 'draft' },
                { label: 'Unpublished', value: 'unpublished' },
              ]}
            />
          </Space>

          <Space>
            <Button
              icon={<DownloadOutlined />}
              disabled={filteredData.length === 0}
              onClick={handleExportCsv}
            >
              Export CSV
            </Button>
            <Button
              icon={<ReloadOutlined spin={produceQuery.isFetching} />}
              onClick={() => void produceQuery.refetch()}
            />
          </Space>
        </div>

        {/* Produce Table */}
        <Table<AdminProduceItem>
          rowKey={(p) => p.id}
          loading={produceQuery.isLoading}
          dataSource={filteredData}
          scroll={{ x: 'max-content' }}
          rowClassName="clickable-row"
          onRow={(p) => ({
            onClick: () => setSelectedId(p.id),
          })}
          pagination={{
            pageSize: 10,
            showSizeChanger: true,
            showTotal: (total, range) =>
              `Showing ${range[0]}-${range[1]} of ${total} listings`,
          }}
          locale={{
            emptyText: (
              <Empty
                image={Empty.PRESENTED_IMAGE_SIMPLE}
                description="No produce listings match your filters"
              />
            ),
          }}
          columns={[
            {
              title: 'Listing',
              render: (_, p) => {
                const imgUrl = resolveMediaUrl(p.mainImageUrl)
                return (
                  <Space size={10} onClick={(e) => e.stopPropagation()}>
                    {imgUrl ? (
                      <Image
                        width={46}
                        height={46}
                        src={imgUrl}
                        alt={p.title}
                        style={{ borderRadius: 8, objectFit: 'cover' }}
                      />
                    ) : (
                      <div
                        style={{
                          width: 46,
                          height: 46,
                          borderRadius: 8,
                          background: 'var(--color-bg-subtle)',
                        }}
                      />
                    )}
                    <div onClick={() => setSelectedId(p.id)} style={{ cursor: 'pointer' }}>
                      <Space size={6}>
                        <Typography.Text strong>{p.title}</Typography.Text>
                        {p.isOrganic && <Tag color="green">Organic</Tag>}
                      </Space>
                      <br />
                      <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                        {categoryOptions.find((x) => x.value === p.category)?.label ??
                          p.category}
                        {p.subType ? ` • ${p.subType}` : ''}
                      </Typography.Text>
                    </div>
                  </Space>
                )
              },
            },
            {
              title: 'Seller Store',
              render: (_, p) => (
                <div>
                  <Typography.Text strong style={{ display: 'block', fontSize: 13 }}>
                    {p.sellerStoreName || `${p.sellerStoreId.slice(0, 8)}…`}
                  </Typography.Text>
                  <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                    {p.sellerCity || '-'}
                  </Typography.Text>
                </div>
              ),
            },
            {
              title: 'Pricing (Base vs Rescue)',
              sorter: (a, b) => a.effectivePrice - b.effectivePrice,
              render: (_, p) => {
                const unitLabel =
                  unitOptions.find((u) => u.value === p.unit)?.label ?? ''
                return (
                  <div className="tabular-nums">
                    <Space size={6}>
                      <Typography.Text strong>
                        {formatLkr(p.effectivePrice)} / {unitLabel}
                      </Typography.Text>
                      {p.discountPercent > 0 && (
                        <Tag color="volcano" style={{ margin: 0 }}>
                          -{p.discountPercent}%
                        </Tag>
                      )}
                    </Space>
                    {p.discountPercent > 0 && (
                      <div>
                        <Typography.Text
                          delete
                          type="secondary"
                          style={{ fontSize: 12 }}
                        >
                          {formatLkr(p.price)}
                        </Typography.Text>
                      </div>
                    )}
                  </div>
                )
              },
            },
            {
              title: 'Stock',
              dataIndex: 'stockQuantity',
              sorter: (a, b) => a.stockQuantity - b.stockQuantity,
              render: (qty: number, p) => {
                const unitLabel =
                  unitOptions.find((u) => u.value === p.unit)?.label ?? ''
                return (
                  <Typography.Text
                    strong={qty <= 3}
                    type={qty <= 0 ? 'danger' : qty <= 3 ? 'warning' : undefined}
                    className="tabular-nums"
                  >
                    {qty} {unitLabel}
                  </Typography.Text>
                )
              },
            },
            {
              title: 'Expiry',
              dataIndex: 'expiryDate',
              sorter: (a, b) =>
                new Date(a.expiryDate).getTime() - new Date(b.expiryDate).getTime(),
              render: (v: string, p) => (
                <div>
                  {getExpiryBadge(v, p.isExpired)}
                  <Typography.Text
                    type="secondary"
                    style={{ display: 'block', fontSize: 11, marginTop: 2 }}
                  >
                    {new Date(v).toLocaleDateString()}
                  </Typography.Text>
                </div>
              ),
            },
            {
              title: 'Status',
              render: (_, p) => getListingStatusTag(p),
            },
            {
              title: 'Rating',
              sorter: (a, b) => a.averageRating - b.averageRating,
              render: (_, p) => (
                <Space size={4} className="tabular-nums">
                  <StarFilled style={{ color: '#f59e0b', fontSize: 13 }} />
                  <Typography.Text strong>
                    {Number(p.averageRating ?? 0).toFixed(1)}
                  </Typography.Text>
                  <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                    ({p.reviewCount})
                  </Typography.Text>
                </Space>
              ),
            },
            {
              title: 'Actions',
              fixed: 'right',
              render: (_, p) => (
                <Space
                  size={6}
                  onClick={(e) => {
                    e.stopPropagation()
                  }}
                >
                  <Button
                    size="small"
                    icon={<EyeOutlined />}
                    onClick={() => setSelectedId(p.id)}
                  >
                    View
                  </Button>
                  <Button
                    size="small"
                    icon={<EditOutlined />}
                    onClick={() => openEdit(p)}
                  >
                    Edit
                  </Button>
                  <Popconfirm
                    title="Soft-delete this produce listing?"
                    description="Removes item from live marketplace and active carts while preserving historical order records."
                    okText="Remove"
                    okButtonProps={{ danger: true }}
                    onConfirm={() => deleteMutation.mutate(p.id)}
                  >
                    <Button
                      size="small"
                      danger
                      icon={<DeleteOutlined />}
                      loading={deletingId === p.id}
                    >
                      Remove
                    </Button>
                  </Popconfirm>
                </Space>
              ),
            },
          ]}
        />
      </Card>

      {/* Live Produce Detail Drawer */}
      <Drawer
        title={selected ? selected.title : 'Produce Details'}
        width={640}
        open={Boolean(selected)}
        onClose={() => setSelectedId(null)}
        extra={
          selected ? (
            <Space>
              <Button icon={<EditOutlined />} onClick={() => openEdit(selected)}>
                Edit
              </Button>
              <Popconfirm
                title="Remove this produce listing?"
                description="Soft-deletes from catalog without breaking past orders."
                okText="Remove"
                okButtonProps={{ danger: true }}
                onConfirm={() => deleteMutation.mutate(selected.id)}
              >
                <Button
                  danger
                  icon={<DeleteOutlined />}
                  loading={deletingId === selected.id}
                >
                  Remove
                </Button>
              </Popconfirm>
            </Space>
          ) : null
        }
      >
        {selected && (
          <Space direction="vertical" size={16} style={{ width: '100%' }}>
            <Descriptions bordered size="small" column={2}>
              <Descriptions.Item label="Listing ID" span={2}>
                <Typography.Text copyable>{selected.id}</Typography.Text>
              </Descriptions.Item>
              <Descriptions.Item label="Seller Store">
                {selected.sellerStoreName || selected.sellerStoreId}
              </Descriptions.Item>
              <Descriptions.Item label="Seller City">
                {selected.sellerCity || '-'}
              </Descriptions.Item>
              <Descriptions.Item label="Status">
                {getListingStatusTag(selected)}
              </Descriptions.Item>
              <Descriptions.Item label="Category">
                {categoryOptions.find((x) => x.value === selected.category)?.label ??
                  selected.category}
                {selected.subType ? ` (${selected.subType})` : ''}
              </Descriptions.Item>
              <Descriptions.Item label="Base Price">
                {formatLkr(selected.price)}
              </Descriptions.Item>
              <Descriptions.Item label="Effective Price">
                <Space size={6}>
                  <Typography.Text strong>
                    {formatLkr(selected.effectivePrice)}
                  </Typography.Text>
                  {selected.discountPercent > 0 && (
                    <Tag color="volcano">-{selected.discountPercent}% Rescue</Tag>
                  )}
                </Space>
              </Descriptions.Item>
              <Descriptions.Item label="Stock Quantity">
                {selected.stockQuantity}{' '}
                {unitOptions.find((x) => x.value === selected.unit)?.label ?? ''}
              </Descriptions.Item>
              <Descriptions.Item label="Organic">
                {selected.isOrganic ? (
                  <Tag color="green">Certified Organic</Tag>
                ) : (
                  'Standard'
                )}
              </Descriptions.Item>
              <Descriptions.Item label="Expiry Date">
                {new Date(selected.expiryDate).toLocaleString()}{' '}
                {getExpiryBadge(selected.expiryDate, selected.isExpired)}
              </Descriptions.Item>
              <Descriptions.Item label="Harvest Date">
                {selected.harvestDate
                  ? new Date(selected.harvestDate).toLocaleDateString()
                  : '-'}
              </Descriptions.Item>
              <Descriptions.Item label="Rating">
                {Number(selected.averageRating ?? 0).toFixed(1)} ★ (
                {selected.reviewCount} reviews)
              </Descriptions.Item>
              <Descriptions.Item label="Created">
                {new Date(selected.createdAt).toLocaleString()}
              </Descriptions.Item>
              <Descriptions.Item label="Description" span={2}>
                {selected.description || '-'}
              </Descriptions.Item>
            </Descriptions>

            <div>
              <Typography.Text strong style={{ display: 'block', marginBottom: 8 }}>
                Product Media
              </Typography.Text>
              <Space wrap>
                {resolveMediaUrl(selected.mainImageUrl) && (
                  <Image
                    width={220}
                    src={resolveMediaUrl(selected.mainImageUrl)}
                    alt={selected.title}
                    style={{ borderRadius: 10, objectFit: 'cover' }}
                  />
                )}
                {(selected.galleryImageUrls ?? []).map((url) => {
                  const resolved = resolveMediaUrl(url)
                  return resolved ? (
                    <Image
                      key={url}
                      width={120}
                      src={resolved}
                      alt="Gallery"
                      style={{ borderRadius: 8, objectFit: 'cover' }}
                    />
                  ) : null
                })}
              </Space>
            </div>
          </Space>
        )}
      </Drawer>

      {/* Edit Produce Modal */}
      <Modal
        title={editing ? `Edit Produce - ${editing.title}` : 'Edit Produce'}
        open={Boolean(editing)}
        onCancel={() => setEditing(null)}
        okText="Save Changes"
        confirmLoading={updateMutation.isPending}
        onOk={async () => {
          const values = await form.validateFields()
          if (!editing) return
          const req: UpdateProduceRequest = {
            title: values.title,
            description: values.description,
            category: values.category,
            subType: values.subType,
            price: values.price,
            unit: values.unit,
            stockQuantity: values.stockQuantity,
            expiryDate: values.expiryDate,
            harvestDate: values.harvestDate,
            isOrganic: values.isOrganic,
            mainImageUrl: values.mainImageUrl,
            galleryImageUrls: values.galleryCsv
              ? values.galleryCsv
                  .split(',')
                  .map((s) => s.trim())
                  .filter(Boolean)
              : [],
            visibilityStatus: values.visibilityStatus,
          }
          updateMutation.mutate({ id: editing.id, req })
        }}
      >
        <Form form={form} layout="vertical">
          <Form.Item name="title" label="Title" rules={[{ required: true }]}>
            <Input />
          </Form.Item>
          <Form.Item
            name="description"
            label="Description"
            rules={[{ required: true }]}
          >
            <Input.TextArea rows={3} />
          </Form.Item>

          <Row gutter={12}>
            <Col span={12}>
              <Form.Item
                name="category"
                label="Category"
                rules={[{ required: true }]}
              >
                <Select options={categoryOptions} />
              </Form.Item>
            </Col>
            <Col span={12}>
              <Form.Item name="subType" label="Sub-type">
                <Input />
              </Form.Item>
            </Col>
          </Row>

          <Row gutter={12}>
            <Col span={8}>
              <Form.Item
                name="price"
                label="Base Price (LKR)"
                rules={[{ required: true }]}
              >
                <InputNumber style={{ width: '100%' }} min={0} step={1} />
              </Form.Item>
            </Col>
            <Col span={8}>
              <Form.Item name="unit" label="Unit" rules={[{ required: true }]}>
                <Select options={unitOptions} />
              </Form.Item>
            </Col>
            <Col span={8}>
              <Form.Item
                name="stockQuantity"
                label="Stock"
                rules={[{ required: true }]}
              >
                <InputNumber style={{ width: '100%' }} min={0} step={1} />
              </Form.Item>
            </Col>
          </Row>

          <Row gutter={12}>
            <Col span={12}>
              <Form.Item
                name="expiryDate"
                label="Expiry Date (ISO)"
                rules={[{ required: true }]}
              >
                <Input placeholder="2026-12-01T00:00:00Z" />
              </Form.Item>
            </Col>
            <Col span={12}>
              <Form.Item name="harvestDate" label="Harvest Date (ISO)">
                <Input placeholder="2026-11-25T00:00:00Z" />
              </Form.Item>
            </Col>
          </Row>

          <Row gutter={12}>
            <Col span={12}>
              <Form.Item
                name="visibilityStatus"
                label="Visibility"
                rules={[{ required: true }]}
              >
                <Select options={visibilityOptions} />
              </Form.Item>
            </Col>
            <Col span={12}>
              <Form.Item
                name="isOrganic"
                label="Organic Certified"
                valuePropName="checked"
              >
                <Switch />
              </Form.Item>
            </Col>
          </Row>

          <Form.Item
            name="mainImageUrl"
            label="Main Image URL"
            rules={[{ required: true }]}
          >
            <Input />
          </Form.Item>
          <Form.Item label="Upload Replacement Image">
            <input
              type="file"
              accept=".jpg,.jpeg,.png,.webp,image/jpeg,image/png,image/webp"
              onChange={(e) => {
                const next = e.target.files?.[0]
                void onPickMainImage(next)
                e.currentTarget.value = ''
              }}
              disabled={uploadingMainImage}
            />
            {uploadingMainImage && (
              <Typography.Text type="secondary" style={{ marginLeft: 8 }}>
                Uploading...
              </Typography.Text>
            )}
          </Form.Item>
          <Form.Item
            name="galleryCsv"
            label="Gallery Image URLs (comma-separated)"
          >
            <Input />
          </Form.Item>
        </Form>
      </Modal>
    </div>
  )
}
