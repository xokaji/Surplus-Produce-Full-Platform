import {
  AlertOutlined,
  CarOutlined,
  CheckCircleOutlined,
  DownloadOutlined,
  EnvironmentOutlined,
  EyeOutlined,
  PhoneOutlined,
  ReloadOutlined,
  SearchOutlined,
  ShopOutlined,
  ToolOutlined,
} from '@ant-design/icons'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import {
  Alert,
  Badge,
  Button,
  Card,
  Col,
  Descriptions,
  Divider,
  Drawer,
  Empty,
  Form,
  Input,
  Modal,
  Radio,
  Row,
  Segmented,
  Select,
  Space,
  Statistic,
  Table,
  Tag,
  Typography,
  message,
} from 'antd'
import { useEffect, useMemo, useState } from 'react'
import { useSearchParams } from 'react-router-dom'
import { getAdminOrders, resolveOrderDispute } from '../api/orders'
import type {
  AdminOrder,
  AdminOrderItem,
  DeliveryStatus,
  DisputeResolutionAction,
  OrderStatus,
  ResolveOrderDisputeRequest,
} from '../api/types'
import { useAuth } from '../auth/AuthContext'
import { exportCsv } from '../utils/exportCsv'

type OrderTabKey =
  | 'all'
  | 'disputed'
  | 'driver-unavailable'
  | 'in-progress'
  | 'completed'
  | 'cancelled'

type FulfillmentFilter = 'All' | 'Delivery' | 'Pickup'

function formatLkr(value: number): string {
  return `LKR ${Number(value || 0).toLocaleString('en-LK', {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  })}`
}

function formatOrderStatusLabel(status: OrderStatus): string {
  switch (status) {
    case 'PendingSellerConfirmation':
      return 'Pending Seller'
    case 'SellerConfirmed':
      return 'Seller Confirmed'
    case 'ReadyForPickup':
      return 'Ready for Pickup'
    case 'PickedUp':
      return 'Picked Up'
    default:
      return status
  }
}

function orderStatusTag(status: OrderStatus) {
  switch (status) {
    case 'Completed':
    case 'Delivered':
    case 'PickedUp':
      return <Tag color="success">{formatOrderStatusLabel(status)}</Tag>
    case 'Cancelled':
    case 'Rejected':
      return <Tag color="error">{formatOrderStatusLabel(status)}</Tag>
    case 'Pending':
    case 'PendingSellerConfirmation':
      return <Tag color="warning">{formatOrderStatusLabel(status)}</Tag>
    case 'Dispatched':
    case 'ReadyForPickup':
    case 'SellerConfirmed':
    case 'Accepted':
    default:
      return <Tag color="processing">{formatOrderStatusLabel(status)}</Tag>
  }
}

function deliveryStatusTag(status: DeliveryStatus, fulfillmentType: string) {
  if (fulfillmentType === 'Pickup' && status === 'None') {
    return <Tag>Store Pickup</Tag>
  }
  switch (status) {
    case 'Delivered':
      return <Tag color="success">Delivered</Tag>
    case 'PickedUp':
      return <Tag color="cyan">In Transit</Tag>
    case 'Assigned':
      return <Tag color="blue">Driver Assigned</Tag>
    case 'SearchingDriver':
    case 'PendingAssignment':
      return <Tag color="gold">Searching Driver</Tag>
    case 'DriverNotAvailable':
      return <Tag color="volcano">No Driver Found</Tag>
    case 'Cancelled':
      return <Tag color="error">Delivery Cancelled</Tag>
    case 'None':
    default:
      return <Tag>None</Tag>
  }
}

function isCompletedOrder(o: AdminOrder): boolean {
  return (
    o.status === 'Completed' || o.status === 'Delivered' || o.status === 'PickedUp'
  )
}

function isCancelledOrder(o: AdminOrder): boolean {
  return o.status === 'Cancelled' || o.status === 'Rejected'
}

export function OrdersPage() {
  const { idToken } = useAuth()
  const qc = useQueryClient()
  const [searchParams, setSearchParams] = useSearchParams()

  const initialTab = (searchParams.get('tab') as OrderTabKey | null) ?? 'all'
  const initialSearch = searchParams.get('search') ?? ''

  const [activeTab, setActiveTab] = useState<OrderTabKey>(
    [
      'all',
      'disputed',
      'driver-unavailable',
      'in-progress',
      'completed',
      'cancelled',
    ].includes(initialTab)
      ? initialTab
      : 'all',
  )
  const [search, setSearch] = useState<string>(initialSearch)
  const [fulfillmentFilter, setFulfillmentFilter] = useState<FulfillmentFilter>('All')
  const [selectedOrderId, setSelectedOrderId] = useState<string | null>(null)
  const [resolvingOrderId, setResolvingOrderId] = useState<string | null>(null)
  const [disputeForm] = Form.useForm<ResolveOrderDisputeRequest>()

  // Sync URL query params when navigated from Triage Popover or SupportTicket relatedOrderId
  useEffect(() => {
    const qTab = searchParams.get('tab') as OrderTabKey | null
    const qSearch = searchParams.get('search')
    if (
      qTab &&
      [
        'all',
        'disputed',
        'driver-unavailable',
        'in-progress',
        'completed',
        'cancelled',
      ].includes(qTab)
    ) {
      setActiveTab(qTab)
    }
    if (qSearch !== null) {
      setSearch(qSearch)
    }
  }, [searchParams])

  const ordersQuery = useQuery({
    queryKey: ['admin-orders'],
    queryFn: () => getAdminOrders(idToken!),
    enabled: Boolean(idToken),
  })

  const allOrders = useMemo(() => ordersQuery.data ?? [], [ordersQuery.data])

  // Derive open Drawer and Dispute Modal orders live from React Query cache
  const selectedOrder = useMemo(
    () => allOrders.find((o) => o.id === selectedOrderId) ?? null,
    [allOrders, selectedOrderId],
  )

  const resolvingOrder = useMemo(
    () => allOrders.find((o) => o.id === resolvingOrderId) ?? null,
    [allOrders, resolvingOrderId],
  )

  const resolveMutation = useMutation({
    mutationFn: ({
      id,
      payload,
    }: {
      id: string
      payload: ResolveOrderDisputeRequest
    }) => resolveOrderDispute(idToken!, id, payload),
    onSuccess: async () => {
      message.success('Order dispute resolved and status updated')
      setResolvingOrderId(null)
      disputeForm.resetFields()
      await Promise.all([
        qc.invalidateQueries({ queryKey: ['admin-orders'] }),
        qc.invalidateQueries({ queryKey: ['dashboard-summary'] }),
      ])
    },
    onError: (err: unknown) => {
      const apiMsg =
        (err as { response?: { data?: { message?: string } } })?.response?.data
          ?.message ??
        (err instanceof Error ? err.message : 'Failed to resolve order dispute')
      message.error(apiMsg)
    },
  })

  const tabCounts = useMemo(() => {
    return {
      all: allOrders.length,
      disputed: allOrders.filter((o) => o.requiresAdminReview).length,
      driverUnavailable: allOrders.filter(
        (o) => o.deliveryStatus === 'DriverNotAvailable' && !isCancelledOrder(o),
      ).length,
      inProgress: allOrders.filter(
        (o) => !isCompletedOrder(o) && !isCancelledOrder(o),
      ).length,
      completed: allOrders.filter(isCompletedOrder).length,
      cancelled: allOrders.filter(isCancelledOrder).length,
    }
  }, [allOrders])

  const filteredOrders = useMemo(() => {
    const q = search.trim().toLowerCase()
    return allOrders.filter((o) => {
      if (activeTab === 'disputed' && !o.requiresAdminReview) return false
      if (
        activeTab === 'driver-unavailable' &&
        (o.deliveryStatus !== 'DriverNotAvailable' || isCancelledOrder(o))
      ) {
        return false
      }
      if (
        activeTab === 'in-progress' &&
        (isCompletedOrder(o) || isCancelledOrder(o))
      ) {
        return false
      }
      if (activeTab === 'completed' && !isCompletedOrder(o)) return false
      if (activeTab === 'cancelled' && !isCancelledOrder(o)) return false

      if (fulfillmentFilter !== 'All' && o.fulfillmentType !== fulfillmentFilter) {
        return false
      }

      if (q) {
        const haystack = [
          o.id,
          o.buyerName,
          o.buyerPhone,
          o.contactPhone,
          o.sellerStoreName,
          o.sellerCity,
          o.assignedDriverName,
          o.deliveryCity,
          o.deliveryDistrict,
          o.status,
          o.deliveryStatus,
        ]
          .filter(Boolean)
          .join(' ')
          .toLowerCase()
        if (!haystack.includes(q)) return false
      }

      return true
    })
  }, [allOrders, activeTab, fulfillmentFilter, search])

  const openResolveModal = (order: AdminOrder) => {
    setResolvingOrderId(order.id)
    const defaultAction: DisputeResolutionAction =
      order.fulfillmentType === 'Delivery'
        ? 'RebroadcastDriver'
        : 'CancelAndRestoreStock'
    disputeForm.setFieldsValue({
      action: defaultAction,
      resolutionNote: '',
    })
  }

  const handleExportCsv = () => {
    exportCsv(
      `surplify-orders-${activeTab}.csv`,
      filteredOrders.map((o) => ({
        OrderId: o.id,
        CreatedAt: o.createdAt,
        BuyerName: o.buyerName,
        ContactPhone: o.contactPhone ?? o.buyerPhone ?? '',
        SellerStore: o.sellerStoreName,
        SellerCity: o.sellerCity ?? '',
        FulfillmentType: o.fulfillmentType,
        PaymentMethod: o.paymentMethod,
        OrderStatus: o.status,
        DeliveryStatus: o.deliveryStatus,
        AssignedDriver: o.assignedDriverName ?? '',
        DeliveryFeeLkr: o.deliveryFee,
        TotalAmountLkr: o.totalAmount,
        RequiresAdminReview: o.requiresAdminReview ? 'Yes' : 'No',
        AdminReviewReason: o.adminReviewReason ?? '',
      })),
    )
  }

  const totalFilteredGmv = useMemo(
    () => filteredOrders.reduce((sum, o) => sum + o.totalAmount, 0),
    [filteredOrders],
  )

  return (
    <div>
      {/* KPI Summary Strip */}
      <Row gutter={[14, 14]} style={{ marginBottom: 16 }}>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Filtered Orders"
              value={filteredOrders.length}
              suffix={`/ ${allOrders.length}`}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Filtered Order Value"
              value={totalFilteredGmv}
              precision={2}
              prefix="LKR "
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Needs Admin Review"
              value={tabCounts.disputed}
              valueStyle={{
                color: tabCounts.disputed > 0 ? '#dc2626' : undefined,
              }}
              prefix={<AlertOutlined />}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Driver Unavailable"
              value={tabCounts.driverUnavailable}
              valueStyle={{
                color: tabCounts.driverUnavailable > 0 ? '#d97706' : undefined,
              }}
              prefix={<CarOutlined />}
            />
          </Card>
        </Col>
      </Row>

      {ordersQuery.isError && (
        <Alert
          type="error"
          showIcon
          style={{ marginBottom: 16 }}
          message="Failed to load marketplace orders"
          description={
            ordersQuery.error instanceof Error
              ? ordersQuery.error.message
              : 'Unable to reach /api/admin/orders.'
          }
          action={
            <Button size="small" danger onClick={() => void ordersQuery.refetch()}>
              Retry
            </Button>
          }
        />
      )}

      <Card styles={{ body: { padding: 18 } }}>
        {/* Filter Tabs & Controls */}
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
          <Segmented<OrderTabKey>
            value={activeTab}
            onChange={(val) => {
              setActiveTab(val)
              const nextParams = new URLSearchParams(searchParams)
              if (val === 'all') nextParams.delete('tab')
              else nextParams.set('tab', val)
              setSearchParams(nextParams, { replace: true })
            }}
            options={[
              { label: `All (${tabCounts.all})`, value: 'all' },
              {
                label: (
                  <Space size={6}>
                    <span>Disputed</span>
                    {tabCounts.disputed > 0 && (
                      <Badge count={tabCounts.disputed} size="small" />
                    )}
                  </Space>
                ),
                value: 'disputed',
              },
              {
                label: `No Driver (${tabCounts.driverUnavailable})`,
                value: 'driver-unavailable',
              },
              { label: `In Progress (${tabCounts.inProgress})`, value: 'in-progress' },
              { label: `Completed (${tabCounts.completed})`, value: 'completed' },
              { label: `Cancelled (${tabCounts.cancelled})`, value: 'cancelled' },
            ]}
          />

          <Space wrap>
            <Input
              allowClear
              prefix={<SearchOutlined style={{ color: 'var(--color-text-muted)' }} />}
              placeholder="Search Order ID, buyer, store, driver..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              style={{ width: 260 }}
            />
            <Select<FulfillmentFilter>
              value={fulfillmentFilter}
              onChange={setFulfillmentFilter}
              style={{ width: 150 }}
              options={[
                { label: 'All Fulfillment', value: 'All' },
                { label: 'Delivery Only', value: 'Delivery' },
                { label: 'Pickup Only', value: 'Pickup' },
              ]}
            />
            <Button
              icon={<DownloadOutlined />}
              disabled={filteredOrders.length === 0}
              onClick={handleExportCsv}
            >
              Export CSV
            </Button>
            <Button
              icon={<ReloadOutlined spin={ordersQuery.isFetching} />}
              onClick={() => void ordersQuery.refetch()}
            />
          </Space>
        </div>

        {/* Orders Table */}
        <Table<AdminOrder>
          rowKey={(o) => o.id}
          loading={ordersQuery.isLoading}
          dataSource={filteredOrders}
          scroll={{ x: 'max-content' }}
          rowClassName="clickable-row"
          onRow={(order) => ({
            onClick: () => setSelectedOrderId(order.id),
          })}
          pagination={{
            pageSize: 10,
            showSizeChanger: true,
            showTotal: (total, range) =>
              `Showing ${range[0]}-${range[1]} of ${total} orders`,
          }}
          locale={{
            emptyText: (
              <Empty
                image={Empty.PRESENTED_IMAGE_SIMPLE}
                description="No orders match your selected filters"
              />
            ),
          }}
          columns={[
            {
              title: 'Order ID',
              dataIndex: 'id',
              width: 135,
              render: (id: string, o) => (
                <div onClick={(e) => e.stopPropagation()}>
                  <Typography.Text code copyable={{ text: id }} style={{ fontSize: 12 }}>
                    #{id.slice(0, 8)}
                  </Typography.Text>
                  {o.requiresAdminReview && (
                    <div>
                      <Tag color="error" style={{ marginTop: 4, fontSize: 11 }}>
                        Needs Review
                      </Tag>
                    </div>
                  )}
                </div>
              ),
            },
            {
              title: 'Created',
              dataIndex: 'createdAt',
              sorter: (a, b) =>
                new Date(a.createdAt).getTime() - new Date(b.createdAt).getTime(),
              defaultSortOrder: 'descend',
              render: (v: string) => (
                <span style={{ fontSize: 13 }}>{new Date(v).toLocaleString()}</span>
              ),
            },
            {
              title: 'Buyer',
              render: (_, o) => (
                <div>
                  <Typography.Text strong style={{ display: 'block', fontSize: 13 }}>
                    {o.buyerName || 'Buyer'}
                  </Typography.Text>
                  <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                    {o.contactPhone || o.buyerPhone || o.deliveryCity || '-'}
                  </Typography.Text>
                </div>
              ),
            },
            {
              title: 'Seller Store',
              render: (_, o) => (
                <div>
                  <Typography.Text strong style={{ display: 'block', fontSize: 13 }}>
                    {o.sellerStoreName || '-'}
                  </Typography.Text>
                  <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                    {o.sellerCity || '-'}
                  </Typography.Text>
                </div>
              ),
            },
            {
              title: 'Fulfillment & Pay',
              render: (_, o) => (
                <Space direction="vertical" size={2}>
                  <Tag color={o.fulfillmentType === 'Delivery' ? 'blue' : 'purple'}>
                    {o.fulfillmentType}
                  </Tag>
                  <Tag color="default" style={{ fontSize: 11 }}>
                    COD
                  </Tag>
                </Space>
              ),
            },
            {
              title: 'Total (LKR)',
              dataIndex: 'totalAmount',
              sorter: (a, b) => a.totalAmount - b.totalAmount,
              render: (v: number, o) => (
                <div className="tabular-nums">
                  <Typography.Text strong style={{ display: 'block' }}>
                    {formatLkr(v)}
                  </Typography.Text>
                  {o.fulfillmentType === 'Delivery' && (
                    <Typography.Text type="secondary" style={{ fontSize: 11 }}>
                      Incl. {formatLkr(o.deliveryFee)} fee
                    </Typography.Text>
                  )}
                </div>
              ),
            },
            {
              title: 'Order Status',
              dataIndex: 'status',
              render: (status: OrderStatus) => orderStatusTag(status),
            },
            {
              title: 'Delivery / Driver',
              render: (_, o) => (
                <div>
                  {deliveryStatusTag(o.deliveryStatus, o.fulfillmentType)}
                  {o.assignedDriverName && (
                    <Typography.Text
                      type="secondary"
                      style={{ display: 'block', fontSize: 11, marginTop: 2 }}
                    >
                      {o.assignedDriverName}
                    </Typography.Text>
                  )}
                </div>
              ),
            },
            {
              title: 'Actions',
              fixed: 'right',
              render: (_, o) => {
                const canIntervene =
                  o.requiresAdminReview ||
                  o.deliveryStatus === 'DriverNotAvailable' ||
                  (!isCompletedOrder(o) && !isCancelledOrder(o))
                return (
                  <Space
                    size={6}
                    onClick={(e) => {
                      e.stopPropagation()
                    }}
                  >
                    <Button
                      size="small"
                      icon={<EyeOutlined />}
                      onClick={() => setSelectedOrderId(o.id)}
                    >
                      Inspect
                    </Button>
                    {canIntervene && (
                      <Button
                        size="small"
                        type={o.requiresAdminReview ? 'primary' : 'default'}
                        danger={o.requiresAdminReview}
                        icon={<ToolOutlined />}
                        onClick={() => openResolveModal(o)}
                      >
                        {o.requiresAdminReview ? 'Resolve' : 'Intervene'}
                      </Button>
                    )}
                  </Space>
                )
              },
            },
          ]}
        />
      </Card>

      {/* Live Order Detail Drawer */}
      <Drawer
        title={
          selectedOrder
            ? `Order #${selectedOrder.id.slice(0, 8)} - ${selectedOrder.sellerStoreName}`
            : 'Order Details'
        }
        width={680}
        open={Boolean(selectedOrder)}
        onClose={() => setSelectedOrderId(null)}
        extra={
          selectedOrder && (
            <Space>
              {(!isCompletedOrder(selectedOrder) && !isCancelledOrder(selectedOrder)) ||
              selectedOrder.requiresAdminReview ? (
                <Button
                  type="primary"
                  danger={selectedOrder.requiresAdminReview}
                  icon={<ToolOutlined />}
                  onClick={() => openResolveModal(selectedOrder)}
                >
                  {selectedOrder.requiresAdminReview
                    ? 'Resolve Dispute'
                    : 'Admin Intervention'}
                </Button>
              ) : null}
            </Space>
          )
        }
      >
        {selectedOrder && (
          <Space direction="vertical" size={16} style={{ width: '100%' }}>
            {selectedOrder.requiresAdminReview && (
              <Alert
                type="error"
                showIcon
                message="Requires Administrator Dispute Resolution"
                description={
                  selectedOrder.adminReviewReason ||
                  'This order was flagged for manual review (e.g., driver cancelled after pickup or fulfillment exception).'
                }
                action={
                  <Button
                    size="small"
                    type="primary"
                    danger
                    onClick={() => openResolveModal(selectedOrder)}
                  >
                    Resolve Now
                  </Button>
                }
              />
            )}

            {!selectedOrder.requiresAdminReview && selectedOrder.adminReviewReason && (
              <Alert
                type="info"
                showIcon
                icon={<CheckCircleOutlined />}
                message="Admin Audit / Resolution Note"
                description={selectedOrder.adminReviewReason}
              />
            )}

            {/* Status Overview */}
            <Descriptions bordered size="small" column={2}>
              <Descriptions.Item label="Full Order ID" span={2}>
                <Typography.Text copyable>{selectedOrder.id}</Typography.Text>
              </Descriptions.Item>
              <Descriptions.Item label="Order Status">
                {orderStatusTag(selectedOrder.status)}
              </Descriptions.Item>
              <Descriptions.Item label="Delivery Status">
                {deliveryStatusTag(
                  selectedOrder.deliveryStatus,
                  selectedOrder.fulfillmentType,
                )}
              </Descriptions.Item>
              <Descriptions.Item label="Fulfillment">
                <Tag color={selectedOrder.fulfillmentType === 'Delivery' ? 'blue' : 'purple'}>
                  {selectedOrder.fulfillmentType}
                </Tag>
              </Descriptions.Item>
              <Descriptions.Item label="Payment Mode">
                {selectedOrder.paymentMethod === 'OnlinePayHere' ? (
                  <Space size={6}>
                    <Tag color="blue">Online Payment (PayHere)</Tag>
                    {selectedOrder.paymentStatus && (
                      <Tag
                        color={
                          selectedOrder.paymentStatus === 'Paid'
                            ? 'success'
                            : selectedOrder.paymentStatus.includes('Refund')
                              ? 'warning'
                              : 'default'
                        }
                      >
                        {selectedOrder.paymentStatus}
                      </Tag>
                    )}
                  </Space>
                ) : (
                  <Tag color="green">Cash on Delivery (Method 1)</Tag>
                )}
              </Descriptions.Item>
              <Descriptions.Item label="Created At">
                {new Date(selectedOrder.createdAt).toLocaleString()}
              </Descriptions.Item>
              <Descriptions.Item label="Last Updated">
                {new Date(selectedOrder.updatedAt).toLocaleString()}
              </Descriptions.Item>
              {selectedOrder.completedAt && (
                <Descriptions.Item label="Completed At" span={2}>
                  {new Date(selectedOrder.completedAt).toLocaleString()}
                </Descriptions.Item>
              )}
            </Descriptions>

            {/* Line Items Breakdown */}
            <div>
              <Typography.Text strong style={{ display: 'block', marginBottom: 8 }}>
                Order Line Items ({selectedOrder.items.length})
              </Typography.Text>
              <Table<AdminOrderItem>
                rowKey={(item) => `${item.produceId}-${item.title}`}
                size="small"
                pagination={false}
                dataSource={selectedOrder.items}
                columns={[
                  { title: 'Produce Item', dataIndex: 'title' },
                  {
                    title: 'Qty',
                    dataIndex: 'quantity',
                    align: 'right',
                  },
                  {
                    title: 'Unit Price',
                    dataIndex: 'unitPrice',
                    align: 'right',
                    render: (v: number) => formatLkr(v),
                  },
                  {
                    title: 'Line Total',
                    dataIndex: 'lineTotal',
                    align: 'right',
                    render: (v: number) => (
                      <Typography.Text strong>{formatLkr(v)}</Typography.Text>
                    ),
                  },
                ]}
              />
              <div
                style={{
                  marginTop: 10,
                  padding: '10px 14px',
                  borderRadius: 10,
                  background: 'var(--color-bg-subtle)',
                  display: 'flex',
                  flexDirection: 'column',
                  gap: 4,
                }}
              >
                <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                  <Typography.Text type="secondary">Delivery Fee</Typography.Text>
                  <Typography.Text className="tabular-nums">
                    {formatLkr(selectedOrder.deliveryFee)}
                  </Typography.Text>
                </div>
                <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                  <Typography.Text strong>Grand Total (COD)</Typography.Text>
                  <Typography.Text strong className="tabular-nums" style={{ fontSize: 16 }}>
                    {formatLkr(selectedOrder.totalAmount)}
                  </Typography.Text>
                </div>
              </div>
            </div>

            <Divider style={{ margin: '4px 0' }} />

            {/* Pickup & Dropoff Logistics */}
            <Row gutter={[12, 12]}>
              <Col xs={24} md={12}>
                <Card
                  size="small"
                  title={
                    <Space size={6}>
                      <ShopOutlined />
                      <span>Seller Pickup Details</span>
                    </Space>
                  }
                >
                  <Typography.Text strong style={{ display: 'block' }}>
                    {selectedOrder.sellerStoreName}
                  </Typography.Text>
                  <Typography.Text type="secondary" style={{ display: 'block', fontSize: 12 }}>
                    {[selectedOrder.sellerStreetAddress, selectedOrder.sellerCity]
                      .filter(Boolean)
                      .join(', ') || 'Store address not specified'}
                  </Typography.Text>
                  {selectedOrder.sellerPhone && (
                    <Typography.Text style={{ display: 'block', fontSize: 12, marginTop: 4 }}>
                      <PhoneOutlined /> {selectedOrder.sellerPhone}
                    </Typography.Text>
                  )}
                  {(selectedOrder.pickupLat !== 0 || selectedOrder.pickupLng !== 0) && (
                    <Typography.Text type="secondary" style={{ display: 'block', fontSize: 11, marginTop: 4 }}>
                      <EnvironmentOutlined /> {selectedOrder.pickupLat.toFixed(5)},{' '}
                      {selectedOrder.pickupLng.toFixed(5)}
                    </Typography.Text>
                  )}
                </Card>
              </Col>

              <Col xs={24} md={12}>
                <Card
                  size="small"
                  title={
                    <Space size={6}>
                      <EnvironmentOutlined />
                      <span>Buyer & Dropoff Details</span>
                    </Space>
                  }
                >
                  <Typography.Text strong style={{ display: 'block' }}>
                    {selectedOrder.buyerName || 'Buyer'}
                  </Typography.Text>
                  <Typography.Text type="secondary" style={{ display: 'block', fontSize: 12 }}>
                    {[
                      selectedOrder.deliveryStreet || selectedOrder.buyerAddressLine1,
                      selectedOrder.deliveryCity || selectedOrder.buyerCity,
                      selectedOrder.deliveryDistrict,
                    ]
                      .filter(Boolean)
                      .join(', ') || 'Pickup at store / no street address'}
                  </Typography.Text>
                  {(selectedOrder.contactPhone || selectedOrder.buyerPhone) && (
                    <Typography.Text style={{ display: 'block', fontSize: 12, marginTop: 4 }}>
                      <PhoneOutlined /> {selectedOrder.contactPhone || selectedOrder.buyerPhone}
                    </Typography.Text>
                  )}
                  {selectedOrder.deliveryDistanceKm > 0 && (
                    <Typography.Text type="secondary" style={{ display: 'block', fontSize: 11, marginTop: 4 }}>
                      Route Distance: {selectedOrder.deliveryDistanceKm.toFixed(2)} km
                    </Typography.Text>
                  )}
                </Card>
              </Col>
            </Row>

            {/* Driver Assignment Details */}
            {selectedOrder.fulfillmentType === 'Delivery' && (
              <Card
                size="small"
                title={
                  <Space size={6}>
                    <CarOutlined />
                    <span>Assigned Driver</span>
                  </Space>
                }
              >
                {selectedOrder.assignedDriverId ? (
                  <Descriptions size="small" column={2}>
                    <Descriptions.Item label="Driver Name">
                      {selectedOrder.assignedDriverName || '-'}
                    </Descriptions.Item>
                    <Descriptions.Item label="Driver Phone">
                      {selectedOrder.assignedDriverPhone || '-'}
                    </Descriptions.Item>
                    <Descriptions.Item label="Driver ID" span={2}>
                      <Typography.Text code>{selectedOrder.assignedDriverId}</Typography.Text>
                    </Descriptions.Item>
                    {selectedOrder.driverRating && (
                      <Descriptions.Item label="Buyer Driver Rating">
                        {selectedOrder.driverRating} ★
                      </Descriptions.Item>
                    )}
                  </Descriptions>
                ) : (
                  <Typography.Text type="secondary">
                    No driver currently assigned ({selectedOrder.deliveryStatus}).
                  </Typography.Text>
                )}
              </Card>
            )}
          </Space>
        )}
      </Drawer>

      {/* Resolve Dispute / Intervention Modal */}
      <Modal
        title={
          resolvingOrder
            ? `Resolve Order #${resolvingOrder.id.slice(0, 8)}`
            : 'Resolve Order Dispute'
        }
        open={Boolean(resolvingOrder)}
        onCancel={() => setResolvingOrderId(null)}
        okText="Apply Resolution"
        confirmLoading={resolveMutation.isPending}
        onOk={async () => {
          if (!resolvingOrder) return
          const values = await disputeForm.validateFields()
          resolveMutation.mutate({
            id: resolvingOrder.id,
            payload: values,
          })
        }}
      >
        {resolvingOrder && (
          <Space direction="vertical" size={14} style={{ width: '100%' }}>
            {resolvingOrder.adminReviewReason && (
              <Alert
                type="warning"
                showIcon
                message="Recorded Issue / Dispute Context"
                description={resolvingOrder.adminReviewReason}
              />
            )}

            <Form form={disputeForm} layout="vertical">
              <Form.Item
                name="action"
                label="Resolution Action"
                rules={[{ required: true, message: 'Select a resolution action' }]}
              >
                <Radio.Group style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
                  <Radio
                    value="RebroadcastDriver"
                    disabled={resolvingOrder.fulfillmentType !== 'Delivery'}
                  >
                    <Typography.Text strong>
                      Re-broadcast to Available Drivers
                    </Typography.Text>
                    <br />
                    <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                      {resolvingOrder.fulfillmentType === 'Delivery'
                        ? 'Clears current driver assignment and dispatches a fresh delivery broadcast.'
                        : 'Only available for Delivery orders (this is a Pickup order).'}
                    </Typography.Text>
                  </Radio>

                  <Radio value="CancelAndRestoreStock">
                    <Typography.Text strong>
                      Cancel Order & Restore Produce Stock
                    </Typography.Text>
                    <br />
                    <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                      Cancels the order and returns ordered quantities back to the seller's live inventory.
                    </Typography.Text>
                  </Radio>

                  <Radio value="CancelWithoutRestock">
                    <Typography.Text strong>
                      Cancel Order Without Restocking (Damaged / Spoiled)
                    </Typography.Text>
                    <br />
                    <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                      Cancels the order when produce was already picked up or spoiled in transit.
                    </Typography.Text>
                  </Radio>

                  <Radio value="MarkCompleted">
                    <Typography.Text strong>Mark Order as Completed</Typography.Text>
                    <br />
                    <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                      Confirms manual handover/settlement and records completion timestamp.
                    </Typography.Text>
                  </Radio>
                </Radio.Group>
              </Form.Item>

              <Form.Item
                name="resolutionNote"
                label="Admin Resolution Note (Audit Trail)"
                rules={[
                  {
                    max: 500,
                    message: 'Resolution note must be under 500 characters',
                  },
                ]}
              >
                <Input.TextArea
                  rows={3}
                  placeholder="Explain why this resolution was chosen (e.g., 'Contacted seller and buyer; re-dispatching nearby driver')..."
                />
              </Form.Item>
            </Form>
          </Space>
        )}
      </Modal>
    </div>
  )
}
