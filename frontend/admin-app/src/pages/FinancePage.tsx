import {
  BankOutlined,
  CheckCircleOutlined,
  CloseCircleOutlined,
  CreditCardOutlined,
  DollarCircleOutlined,
  DownloadOutlined,
  ReloadOutlined,
  RollbackOutlined,
  SearchOutlined,
  TransactionOutlined,
  WalletOutlined,
} from '@ant-design/icons'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import {
  Alert,
  Badge,
  Button,
  Card,
  Col,
  Descriptions,
  Drawer,
  Empty,
  Form,
  Input,
  Modal,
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
import type { ColumnsType } from 'antd/es/table'
import { useMemo, useState } from 'react'
import { useSearchParams } from 'react-router-dom'
import {
  getAdminFinanceLedger,
  getAdminPayouts,
  getAdminRefunds,
  getFinanceSummary,
  markPayoutPaid,
  markRefundCompleted,
  rejectPayoutRequest,
} from '../api/finance'
import type {
  AdminFinanceLedgerEntry,
  AdminPayoutRequest,
  AdminRefundRequest,
  PayoutRequestStatus,
  RefundRequestStatus,
  WalletRole,
} from '../api/types'
import { useAuth } from '../auth/AuthContext'
import { exportCsv } from '../utils/exportCsv'

type FinanceTab = 'payouts' | 'refunds' | 'ledger'

function formatLkr(value: number): string {
  return `LKR ${Number(value || 0).toLocaleString('en-LK', {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  })}`
}

function getErrMessage(err: unknown): string {
  const apiMsg = (err as { response?: { data?: { message?: string } } })?.response?.data?.message
  if (apiMsg) return apiMsg
  return err instanceof Error ? err.message : 'Operation failed. Please try again.'
}

function payoutStatusTag(status: PayoutRequestStatus) {
  switch (status) {
    case 'Paid':
      return <Tag color="success">Paid</Tag>
    case 'Rejected':
      return <Tag color="error">Rejected</Tag>
    default:
      return <Tag color="warning">Pending</Tag>
  }
}

function refundStatusTag(status: RefundRequestStatus) {
  switch (status) {
    case 'Refunded':
      return <Tag color="success">Refunded</Tag>
    case 'Rejected':
      return <Tag color="error">Rejected</Tag>
    default:
      return <Tag color="warning">Pending</Tag>
  }
}

export function FinancePage() {
  const { idToken } = useAuth()
  const queryClient = useQueryClient()
  const [searchParams, setSearchParams] = useSearchParams()

  const rawTab = searchParams.get('tab')
  const activeTab: FinanceTab =
    rawTab === 'refunds' || rawTab === 'ledger' ? rawTab : 'payouts'

  const [search, setSearch] = useState('')
  const [roleFilter, setRoleFilter] = useState<WalletRole | 'ALL'>('ALL')
  const [statusFilter, setStatusFilter] = useState<string>('ALL')
  const [selectedPayoutId, setSelectedPayoutId] = useState<string | null>(null)
  const [actionModal, setActionModal] = useState<{
    kind: 'mark-paid' | 'reject-payout' | 'mark-refunded'
    id: string
    title: string
    amount: number
    subtitle: string
  } | null>(null)
  const [form] = Form.useForm<{ referenceNumber?: string; note?: string }>()

  const summaryQuery = useQuery({
    queryKey: ['admin-finance-summary'],
    queryFn: () => getFinanceSummary(idToken!),
    enabled: Boolean(idToken),
  })

  const payoutsQuery = useQuery({
    queryKey: ['admin-finance-payouts'],
    queryFn: () => getAdminPayouts(idToken!),
    enabled: Boolean(idToken),
  })

  const refundsQuery = useQuery({
    queryKey: ['admin-finance-refunds'],
    queryFn: () => getAdminRefunds(idToken!),
    enabled: Boolean(idToken),
  })

  const ledgerQuery = useQuery({
    queryKey: ['admin-finance-ledger'],
    queryFn: () => getAdminFinanceLedger(idToken!, 150),
    enabled: Boolean(idToken),
  })

  const invalidateAll = () => {
    void queryClient.invalidateQueries({ queryKey: ['admin-finance-summary'] })
    void queryClient.invalidateQueries({ queryKey: ['admin-finance-payouts'] })
    void queryClient.invalidateQueries({ queryKey: ['admin-finance-refunds'] })
    void queryClient.invalidateQueries({ queryKey: ['admin-finance-ledger'] })
    void queryClient.invalidateQueries({ queryKey: ['dashboard-summary'] })
  }

  const processMutation = useMutation({
    mutationFn: async (values: { referenceNumber?: string; note?: string }) => {
      if (!actionModal || !idToken) return
      const payload = {
        referenceNumber: values.referenceNumber?.trim() || null,
        note: values.note?.trim() || null,
      }
      if (actionModal.kind === 'mark-paid') {
        await markPayoutPaid(idToken, actionModal.id, payload)
      } else if (actionModal.kind === 'reject-payout') {
        await rejectPayoutRequest(idToken, actionModal.id, payload)
      } else {
        await markRefundCompleted(idToken, actionModal.id, payload)
      }
    },
    onSuccess: () => {
      message.success('Finance action processed successfully.')
      setActionModal(null)
      form.resetFields()
      invalidateAll()
    },
    onError: (err) => {
      message.error(getErrMessage(err))
    },
  })

  const payouts = payoutsQuery.data ?? []
  const refunds = refundsQuery.data ?? []
  const ledger = ledgerQuery.data ?? []
  const summary = summaryQuery.data

  const selectedPayout = useMemo(
    () => payouts.find((p) => p.id === selectedPayoutId) ?? null,
    [payouts, selectedPayoutId],
  )

  const filteredPayouts = useMemo(() => {
    const q = search.trim().toLowerCase()
    return payouts.filter((p) => {
      if (roleFilter !== 'ALL' && p.role !== roleFilter) return false
      if (statusFilter !== 'ALL' && p.status !== statusFilter) return false
      if (!q) return true
      return (
        p.recipientName.toLowerCase().includes(q) ||
        p.recipientEmail.toLowerCase().includes(q) ||
        p.bankName.toLowerCase().includes(q) ||
        p.accountNumber.toLowerCase().includes(q) ||
        p.id.toLowerCase().includes(q)
      )
    })
  }, [payouts, roleFilter, statusFilter, search])

  const filteredRefunds = useMemo(() => {
    const q = search.trim().toLowerCase()
    return refunds.filter((r) => {
      if (statusFilter !== 'ALL' && r.status !== statusFilter) return false
      if (!q) return true
      return (
        r.buyerName.toLowerCase().includes(q) ||
        r.buyerEmail.toLowerCase().includes(q) ||
        r.orderId.toLowerCase().includes(q) ||
        r.reason.toLowerCase().includes(q)
      )
    })
  }, [refunds, statusFilter, search])

  const filteredLedger = useMemo(() => {
    const q = search.trim().toLowerCase()
    return ledger.filter((l) => {
      if (roleFilter !== 'ALL' && l.role !== roleFilter) return false
      if (!q) return true
      return (
        l.ownerName.toLowerCase().includes(q) ||
        l.description.toLowerCase().includes(q) ||
        l.type.toLowerCase().includes(q) ||
        (l.orderId ?? '').toLowerCase().includes(q)
      )
    })
  }, [ledger, roleFilter, search])

  const refreshAll = () => {
    void summaryQuery.refetch()
    void payoutsQuery.refetch()
    void refundsQuery.refetch()
    void ledgerQuery.refetch()
  }

  const handleExportCsv = () => {
    if (activeTab === 'payouts') {
      exportCsv(
        'surplify-payout-requests.csv',
        filteredPayouts.map((p) => ({
          RequestId: p.id,
          Recipient: p.recipientName,
          Email: p.recipientEmail,
          Role: p.role,
          AmountLkr: p.amount,
          BankName: p.bankName,
          BankBranch: p.bankBranch,
          AccountHolder: p.accountHolderName,
          AccountNumber: p.accountNumber,
          Status: p.status,
          Reference: p.adminReferenceNumber ?? '',
          RequestedAt: p.requestedAt,
        })),
      )
    } else if (activeTab === 'refunds') {
      exportCsv(
        'surplify-online-refunds.csv',
        filteredRefunds.map((r) => ({
          RefundId: r.id,
          OrderId: r.orderId,
          Buyer: r.buyerName,
          BuyerEmail: r.buyerEmail,
          AmountLkr: r.amount,
          Reason: r.reason,
          PayHerePaymentId: r.payHerePaymentId ?? '',
          Status: r.status,
          Reference: r.adminReferenceNumber ?? '',
          CreatedAt: r.createdAt,
        })),
      )
    } else {
      exportCsv(
        'surplify-wallet-ledger.csv',
        filteredLedger.map((l) => ({
          TransactionId: l.id,
          Owner: l.ownerName,
          Role: l.role,
          Type: l.type,
          AmountLkr: l.amount,
          BalanceAfterLkr: l.balanceAfter,
          OrderId: l.orderId ?? '',
          Description: l.description,
          CreatedAt: l.createdAt,
        })),
      )
    }
  }

  const payoutColumns: ColumnsType<AdminPayoutRequest> = [
    {
      title: 'Request',
      dataIndex: 'id',
      width: 120,
      render: (id: string) => (
        <Typography.Text code copyable={{ text: id }}>
          #{id.slice(0, 8)}
        </Typography.Text>
      ),
    },
    {
      title: 'Recipient',
      key: 'recipient',
      render: (_, r) => (
        <div>
          <div style={{ fontWeight: 600 }}>{r.recipientName}</div>
          <Typography.Text type="secondary" style={{ fontSize: 12 }}>
            {r.recipientEmail}
          </Typography.Text>
        </div>
      ),
    },
    {
      title: 'Role',
      dataIndex: 'role',
      width: 100,
      render: (role: WalletRole) => (
        <Tag color={role === 'Seller' ? 'blue' : 'cyan'}>{role}</Tag>
      ),
    },
    {
      title: 'Bank Account',
      key: 'bank',
      render: (_, r) => (
        <div>
          <div style={{ fontWeight: 500 }}>
            {r.bankName} ({r.bankBranch})
          </div>
          <Typography.Text type="secondary" style={{ fontSize: 12 }}>
            {r.accountHolderName} · {r.accountNumber}
          </Typography.Text>
        </div>
      ),
    },
    {
      title: 'Amount',
      dataIndex: 'amount',
      align: 'right',
      render: (amount: number) => (
        <span className="tabular-nums" style={{ fontWeight: 700 }}>
          {formatLkr(amount)}
        </span>
      ),
    },
    {
      title: 'Status',
      dataIndex: 'status',
      width: 110,
      render: (st: PayoutRequestStatus) => payoutStatusTag(st),
    },
    {
      title: 'Requested',
      dataIndex: 'requestedAt',
      width: 165,
      render: (dt: string) => new Date(dt).toLocaleString(),
    },
    {
      title: 'Actions',
      key: 'actions',
      fixed: 'right',
      width: 210,
      render: (_, r) =>
        r.status === 'Pending' ? (
          <Space onClick={(e) => e.stopPropagation()}>
            <Button
              size="small"
              type="primary"
              icon={<CheckCircleOutlined />}
              onClick={() => {
                form.resetFields()
                setActionModal({
                  kind: 'mark-paid',
                  id: r.id,
                  title: 'Mark Bank Payout as Transferred',
                  amount: r.amount,
                  subtitle: `${r.recipientName} · ${r.bankName} (${r.accountNumber})`,
                })
              }}
            >
              Mark Paid
            </Button>
            <Button
              size="small"
              danger
              icon={<CloseCircleOutlined />}
              onClick={() => {
                form.resetFields()
                setActionModal({
                  kind: 'reject-payout',
                  id: r.id,
                  title: 'Reject Payout & Restore Balance',
                  amount: r.amount,
                  subtitle: `${r.recipientName} — funds will return to available wallet balance.`,
                })
              }}
            >
              Reject
            </Button>
          </Space>
        ) : (
          <Typography.Text type="secondary" style={{ fontSize: 12 }}>
            {r.adminReferenceNumber ? `Ref: ${r.adminReferenceNumber}` : 'Processed'}
          </Typography.Text>
        ),
    },
  ]

  const refundColumns: ColumnsType<AdminRefundRequest> = [
    {
      title: 'Order',
      dataIndex: 'orderId',
      width: 120,
      render: (id: string) => (
        <Typography.Text code copyable={{ text: id }}>
          #{id.slice(0, 8)}
        </Typography.Text>
      ),
    },
    {
      title: 'Buyer',
      key: 'buyer',
      render: (_, r) => (
        <div>
          <div style={{ fontWeight: 600 }}>{r.buyerName}</div>
          <Typography.Text type="secondary" style={{ fontSize: 12 }}>
            {r.buyerEmail}
          </Typography.Text>
        </div>
      ),
    },
    {
      title: 'Reason',
      dataIndex: 'reason',
    },
    {
      title: 'PayHere Ref',
      dataIndex: 'payHerePaymentId',
      width: 150,
      render: (ref?: string | null) =>
        ref ? <Typography.Text code>{ref}</Typography.Text> : '—',
    },
    {
      title: 'Refund Amount',
      dataIndex: 'amount',
      align: 'right',
      render: (amount: number) => (
        <span className="tabular-nums" style={{ fontWeight: 700, color: '#dc2626' }}>
          {formatLkr(amount)}
        </span>
      ),
    },
    {
      title: 'Status',
      dataIndex: 'status',
      width: 110,
      render: (st: RefundRequestStatus) => refundStatusTag(st),
    },
    {
      title: 'Action',
      key: 'action',
      fixed: 'right',
      width: 160,
      render: (_, r) =>
        r.status === 'Pending' ? (
          <Button
            size="small"
            type="primary"
            icon={<RollbackOutlined />}
            onClick={() => {
              form.resetFields()
              setActionModal({
                kind: 'mark-refunded',
                id: r.id,
                title: 'Confirm PayHere Online Refund',
                amount: r.amount,
                subtitle: `${r.buyerName} · Order #${r.orderId.slice(0, 8)}`,
              })
            }}
          >
            Mark Refunded
          </Button>
        ) : (
          <Typography.Text type="secondary" style={{ fontSize: 12 }}>
            {r.adminReferenceNumber ? `Ref: ${r.adminReferenceNumber}` : 'Completed'}
          </Typography.Text>
        ),
    },
  ]

  const ledgerColumns: ColumnsType<AdminFinanceLedgerEntry> = [
    {
      title: 'Date',
      dataIndex: 'createdAt',
      width: 170,
      render: (dt: string) => new Date(dt).toLocaleString(),
    },
    {
      title: 'Account Owner',
      key: 'owner',
      render: (_, l) => (
        <Space>
          <span style={{ fontWeight: 600 }}>{l.ownerName}</span>
          <Tag color={l.role === 'Seller' ? 'blue' : 'cyan'}>{l.role}</Tag>
        </Space>
      ),
    },
    {
      title: 'Type',
      dataIndex: 'type',
      width: 170,
      render: (t: string) => <Tag>{t}</Tag>,
    },
    {
      title: 'Description',
      dataIndex: 'description',
    },
    {
      title: 'Amount',
      dataIndex: 'amount',
      align: 'right',
      render: (amount: number) => (
        <span
          className="tabular-nums"
          style={{ fontWeight: 700, color: amount >= 0 ? '#16a34a' : '#d97706' }}
        >
          {amount >= 0 ? '+' : ''}
          {formatLkr(amount)}
        </span>
      ),
    },
    {
      title: 'Balance After',
      dataIndex: 'balanceAfter',
      align: 'right',
      render: (bal: number) => (
        <span className="tabular-nums">{formatLkr(bal)}</span>
      ),
    },
  ]

  const isFetching =
    summaryQuery.isFetching ||
    payoutsQuery.isFetching ||
    refundsQuery.isFetching ||
    ledgerQuery.isFetching

  return (
    <div>
      {/* Header Banner */}
      <Card style={{ marginBottom: 16, borderRadius: 14 }}>
        <div
          style={{
            display: 'flex',
            justifyContent: 'space-between',
            alignItems: 'center',
            flexWrap: 'wrap',
            gap: 12,
          }}
        >
          <Space align="center" size={14}>
            <div
              style={{
                width: 42,
                height: 42,
                borderRadius: 12,
                background: '#166534',
                color: '#ffffff',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                fontSize: 20,
              }}
            >
              <BankOutlined />
            </div>
            <div>
              <Space align="center" size={8}>
                <Typography.Title level={4} style={{ margin: 0 }}>
                  Finance, Wallet Payouts &amp; Online Refunds
                </Typography.Title>
                <Tag color="green">Hybrid Settlement</Tag>
              </Space>
              <Typography.Text type="secondary" style={{ fontSize: 13 }}>
                PayHere online orders settle via Seller &amp; Driver wallets (min payout{' '}
                {formatLkr(summary?.minimumPayoutAmountLkr ?? 500)}). COD delivery orders (cap{' '}
                {formatLkr(summary?.codDeliveryMaxSubtotalLkr ?? 5000)}) settle physically at pickup
                with zero driver debt.
              </Typography.Text>
            </div>
          </Space>

          <Space>
            <Button icon={<DownloadOutlined />} onClick={handleExportCsv}>
              Export CSV
            </Button>
            <Button icon={<ReloadOutlined spin={isFetching} />} onClick={refreshAll}>
              Refresh
            </Button>
          </Space>
        </div>
      </Card>

      {summaryQuery.isError && (
        <Alert
          type="error"
          showIcon
          style={{ marginBottom: 16 }}
          message="Unable to load finance summary"
          description={getErrMessage(summaryQuery.error)}
          action={
            <Button size="small" danger onClick={refreshAll}>
              Retry
            </Button>
          }
        />
      )}

      {/* KPI Strip */}
      <Row gutter={[14, 14]} style={{ marginBottom: 16 }}>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="PayHere Online Collected"
              value={summary?.totalPayHereCollectedLkr ?? 0}
              precision={2}
              prefix={<CreditCardOutlined style={{ color: '#16a34a' }} />}
              suffix="LKR"
              valueStyle={{ color: '#16a34a', fontSize: 20 }}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title={`Pending Payouts (${summary?.pendingPayoutsCount ?? 0})`}
              value={summary?.pendingPayoutsAmountLkr ?? 0}
              precision={2}
              prefix={<WalletOutlined style={{ color: '#d97706' }} />}
              suffix="LKR"
              valueStyle={{ color: '#d97706', fontSize: 20 }}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title={`Online Refund Queue (${summary?.pendingRefundsCount ?? 0})`}
              value={summary?.pendingRefundsAmountLkr ?? 0}
              precision={2}
              prefix={<RollbackOutlined style={{ color: '#dc2626' }} />}
              suffix="LKR"
              valueStyle={{ color: '#dc2626', fontSize: 20 }}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="COD Settled On-Site"
              value={summary?.totalCodSettledOnSiteLkr ?? 0}
              precision={2}
              prefix={<DollarCircleOutlined style={{ color: '#0284c7' }} />}
              suffix="LKR"
              valueStyle={{ color: '#0284c7', fontSize: 20 }}
            />
          </Card>
        </Col>
      </Row>

      {/* Main Content Card */}
      <Card styles={{ body: { padding: 18 } }}>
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
          <Segmented
            value={activeTab}
            onChange={(v) => {
              setStatusFilter('ALL')
              setSearchParams({ tab: String(v) })
            }}
            options={[
              {
                value: 'payouts',
                label: (
                  <Space size={6}>
                    <WalletOutlined />
                    <span>Payout Requests</span>
                    <Badge count={summary?.pendingPayoutsCount ?? 0} size="small" />
                  </Space>
                ),
              },
              {
                value: 'refunds',
                label: (
                  <Space size={6}>
                    <RollbackOutlined />
                    <span>Online Refunds</span>
                    <Badge count={summary?.pendingRefundsCount ?? 0} size="small" />
                  </Space>
                ),
              },
              {
                value: 'ledger',
                label: (
                  <Space size={6}>
                    <TransactionOutlined />
                    <span>Wallet Ledger</span>
                  </Space>
                ),
              },
            ]}
          />

          <Space wrap>
            <Input
              allowClear
              prefix={<SearchOutlined />}
              placeholder="Search name, bank, order..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              style={{ width: 220 }}
            />
            {activeTab !== 'refunds' && (
              <Select
                value={roleFilter}
                onChange={setRoleFilter}
                style={{ width: 130 }}
                options={[
                  { value: 'ALL', label: 'All Roles' },
                  { value: 'Seller', label: 'Sellers' },
                  { value: 'Driver', label: 'Drivers' },
                ]}
              />
            )}
            {activeTab !== 'ledger' && (
              <Select
                value={statusFilter}
                onChange={setStatusFilter}
                style={{ width: 140 }}
                options={
                  activeTab === 'payouts'
                    ? [
                        { value: 'ALL', label: 'All Statuses' },
                        { value: 'Pending', label: 'Pending' },
                        { value: 'Paid', label: 'Paid' },
                        { value: 'Rejected', label: 'Rejected' },
                      ]
                    : [
                        { value: 'ALL', label: 'All Statuses' },
                        { value: 'Pending', label: 'Pending' },
                        { value: 'Refunded', label: 'Refunded' },
                      ]
                }
              />
            )}
          </Space>
        </div>

        {activeTab === 'payouts' && (
          <Table<AdminPayoutRequest>
            rowKey="id"
            columns={payoutColumns}
            dataSource={filteredPayouts}
            loading={payoutsQuery.isLoading}
            scroll={{ x: 'max-content' }}
            rowClassName="clickable-row"
            onRow={(record) => ({
              onClick: () => setSelectedPayoutId(record.id),
            })}
            pagination={{ pageSize: 10, showSizeChanger: true }}
            locale={{
              emptyText: (
                <Empty
                  image={Empty.PRESENTED_IMAGE_SIMPLE}
                  description="No payout requests found"
                />
              ),
            }}
          />
        )}

        {activeTab === 'refunds' && (
          <Table<AdminRefundRequest>
            rowKey="id"
            columns={refundColumns}
            dataSource={filteredRefunds}
            loading={refundsQuery.isLoading}
            scroll={{ x: 'max-content' }}
            pagination={{ pageSize: 10, showSizeChanger: true }}
            locale={{
              emptyText: (
                <Empty
                  image={Empty.PRESENTED_IMAGE_SIMPLE}
                  description="No online refund requests found"
                />
              ),
            }}
          />
        )}

        {activeTab === 'ledger' && (
          <Table<AdminFinanceLedgerEntry>
            rowKey="id"
            columns={ledgerColumns}
            dataSource={filteredLedger}
            loading={ledgerQuery.isLoading}
            scroll={{ x: 'max-content' }}
            pagination={{ pageSize: 12, showSizeChanger: true }}
            locale={{
              emptyText: (
                <Empty
                  image={Empty.PRESENTED_IMAGE_SIMPLE}
                  description="No wallet ledger transactions yet"
                />
              ),
            }}
          />
        )}
      </Card>

      {/* Payout Detail Drawer */}
      <Drawer
        title={selectedPayout ? `Payout Request #${selectedPayout.id.slice(0, 8)}` : 'Payout Details'}
        open={Boolean(selectedPayout)}
        onClose={() => setSelectedPayoutId(null)}
        width={580}
      >
        {selectedPayout && (
          <Descriptions bordered size="small" column={1}>
            <Descriptions.Item label="Recipient">
              {selectedPayout.recipientName} ({selectedPayout.recipientEmail})
            </Descriptions.Item>
            <Descriptions.Item label="Role">
              <Tag color={selectedPayout.role === 'Seller' ? 'blue' : 'cyan'}>
                {selectedPayout.role}
              </Tag>
            </Descriptions.Item>
            <Descriptions.Item label="Amount">
              <strong className="tabular-nums">{formatLkr(selectedPayout.amount)}</strong>
            </Descriptions.Item>
            <Descriptions.Item label="Bank Name">{selectedPayout.bankName}</Descriptions.Item>
            <Descriptions.Item label="Branch">{selectedPayout.bankBranch}</Descriptions.Item>
            <Descriptions.Item label="Account Holder">
              {selectedPayout.accountHolderName}
            </Descriptions.Item>
            <Descriptions.Item label="Account Number">
              <Typography.Text code copyable>
                {selectedPayout.accountNumber}
              </Typography.Text>
            </Descriptions.Item>
            <Descriptions.Item label="Status">
              {payoutStatusTag(selectedPayout.status)}
            </Descriptions.Item>
            <Descriptions.Item label="Transfer Reference">
              {selectedPayout.adminReferenceNumber ?? '—'}
            </Descriptions.Item>
            <Descriptions.Item label="Admin Note">
              {selectedPayout.adminNote ?? '—'}
            </Descriptions.Item>
          </Descriptions>
        )}
      </Drawer>

      {/* Action Confirmation Modal */}
      <Modal
        open={Boolean(actionModal)}
        title={actionModal?.title}
        okText={actionModal?.kind === 'reject-payout' ? 'Reject & Restore' : 'Confirm'}
        okButtonProps={{
          danger: actionModal?.kind === 'reject-payout',
        }}
        confirmLoading={processMutation.isPending}
        onCancel={() => setActionModal(null)}
        onOk={() => {
          void form.validateFields().then((values) => processMutation.mutate(values))
        }}
      >
        {actionModal && (
          <div style={{ marginBottom: 16 }}>
            <Alert
              type={actionModal.kind === 'reject-payout' ? 'warning' : 'info'}
              showIcon
              message={`${formatLkr(actionModal.amount)} — ${actionModal.subtitle}`}
            />
          </div>
        )}
        <Form form={form} layout="vertical">
          {actionModal?.kind !== 'reject-payout' && (
            <Form.Item
              name="referenceNumber"
              label="Bank Transfer / PayHere Refund Reference"
              rules={[{ required: true, message: 'Enter a transfer or refund reference number' }]}
            >
              <Input placeholder="e.g. CEFT-2026-0091 or PH-RF-1002" />
            </Form.Item>
          )}
          <Form.Item
            name="note"
            label={actionModal?.kind === 'reject-payout' ? 'Rejection Reason' : 'Optional Admin Note'}
            rules={
              actionModal?.kind === 'reject-payout'
                ? [{ required: true, message: 'Please provide a rejection reason' }]
                : []
            }
          >
            <Input.TextArea rows={3} placeholder="Add an audit note..." />
          </Form.Item>
        </Form>
      </Modal>
    </div>
  )
}
