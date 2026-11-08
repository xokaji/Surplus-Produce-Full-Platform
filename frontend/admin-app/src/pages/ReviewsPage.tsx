import {
  AlertOutlined,
  DeleteOutlined,
  DownloadOutlined,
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
  Empty,
  Input,
  Popconfirm,
  Rate,
  Row,
  Select,
  Space,
  Statistic,
  Table,
  Tag,
  Typography,
  message,
} from 'antd'
import { useMemo, useState } from 'react'
import { deleteReviewAsAdmin, getAdminReviews } from '../api/reviews'
import type { AdminReviewItem } from '../api/types'
import { useAuth } from '../auth/AuthContext'
import { exportCsv } from '../utils/exportCsv'

type RatingFilter = 'all' | 5 | 4 | 3 | 2 | 1 | 'low'

export function ReviewsPage() {
  const { idToken } = useAuth()
  const qc = useQueryClient()

  const [search, setSearch] = useState('')
  const [ratingFilter, setRatingFilter] = useState<RatingFilter>('all')
  const [deletingId, setDeletingId] = useState<string | null>(null)

  const reviewsQuery = useQuery({
    queryKey: ['admin-reviews'],
    queryFn: () => getAdminReviews(idToken!),
    enabled: Boolean(idToken),
  })

  const deleteMutation = useMutation({
    mutationFn: async (review: AdminReviewItem) => {
      setDeletingId(review.id)
      await deleteReviewAsAdmin(idToken!, review.produceId, review.id)
    },
    onSuccess: async () => {
      message.success('Review deleted and product average rating recalculated')
      await Promise.all([
        qc.invalidateQueries({ queryKey: ['admin-reviews'] }),
        qc.invalidateQueries({ queryKey: ['admin-produce'] }),
      ])
    },
    onError: (err: unknown) => {
      const msg =
        (err as { response?: { data?: { message?: string } } })?.response?.data
          ?.message ??
        (err instanceof Error ? err.message : 'Failed to delete review')
      message.error(msg)
    },
    onSettled: () => setDeletingId(null),
  })

  const allReviews = useMemo(() => reviewsQuery.data ?? [], [reviewsQuery.data])

  const stats = useMemo(() => {
    const total = allReviews.length
    const avg =
      total > 0
        ? allReviews.reduce((sum, r) => sum + r.rating, 0) / total
        : 0
    const fiveStar = allReviews.filter((r) => r.rating === 5).length
    const lowRated = allReviews.filter((r) => r.rating <= 2).length
    return { total, avg, fiveStar, lowRated }
  }, [allReviews])

  const filteredReviews = useMemo(() => {
    const q = search.trim().toLowerCase()
    return allReviews.filter((r) => {
      if (ratingFilter === 'low') {
        if (r.rating > 2) return false
      } else if (ratingFilter !== 'all' && r.rating !== ratingFilter) {
        return false
      }

      if (q) {
        const haystack = [
          r.produceTitle,
          r.sellerStoreName,
          r.userName,
          r.userEmail,
          r.comment,
        ]
          .filter(Boolean)
          .join(' ')
          .toLowerCase()
        if (!haystack.includes(q)) return false
      }

      return true
    })
  }, [allReviews, ratingFilter, search])

  const handleExportCsv = () => {
    exportCsv(
      'surplify-reviews.csv',
      filteredReviews.map((r) => ({
        ReviewId: r.id,
        ProduceId: r.produceId,
        ProduceTitle: r.produceTitle,
        SellerStore: r.sellerStoreName,
        BuyerName: r.userName,
        BuyerEmail: r.userEmail,
        Rating: r.rating,
        Comment: r.comment,
        CreatedAt: r.createdAt,
      })),
    )
  }

  return (
    <div>
      {/* KPI Summary Strip */}
      <Row gutter={[14, 14]} style={{ marginBottom: 16 }}>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic title="Total Buyer Reviews" value={stats.total} />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Platform Avg Rating"
              value={stats.avg}
              precision={2}
              prefix={<StarFilled style={{ color: '#f59e0b' }} />}
              suffix="/ 5.0"
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="5-Star Reviews"
              value={stats.fiveStar}
              valueStyle={{ color: '#16a34a' }}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Low-Rating Alerts (1★-2★)"
              value={stats.lowRated}
              prefix={<AlertOutlined />}
              valueStyle={{ color: stats.lowRated > 0 ? '#dc2626' : undefined }}
            />
          </Card>
        </Col>
      </Row>

      {reviewsQuery.isError && (
        <Alert
          type="error"
          showIcon
          style={{ marginBottom: 16 }}
          message="Failed to load buyer reviews"
          description={
            reviewsQuery.error instanceof Error
              ? reviewsQuery.error.message
              : 'Unable to reach /api/admin/reviews.'
          }
          action={
            <Button size="small" danger onClick={() => void reviewsQuery.refetch()}>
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
              placeholder="Search product, seller store, buyer, or comment..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              style={{ width: 300 }}
            />
            <Select<RatingFilter>
              value={ratingFilter}
              onChange={setRatingFilter}
              style={{ width: 185 }}
              options={[
                { label: 'All Star Ratings', value: 'all' },
                { label: 'Low Ratings (1★-2★)', value: 'low' },
                { label: '5 Stars (★★★★★)', value: 5 },
                { label: '4 Stars (★★★★)', value: 4 },
                { label: '3 Stars (★★★)', value: 3 },
                { label: '2 Stars (★★)', value: 2 },
                { label: '1 Star (★)', value: 1 },
              ]}
            />
          </Space>

          <Space>
            <Button
              icon={<DownloadOutlined />}
              disabled={filteredReviews.length === 0}
              onClick={handleExportCsv}
            >
              Export CSV
            </Button>
            <Button
              icon={<ReloadOutlined spin={reviewsQuery.isFetching} />}
              onClick={() => void reviewsQuery.refetch()}
            />
          </Space>
        </div>

        {/* Reviews Table */}
        <Table<AdminReviewItem>
          rowKey={(r) => r.id}
          loading={reviewsQuery.isLoading}
          dataSource={filteredReviews}
          scroll={{ x: 'max-content' }}
          pagination={{
            pageSize: 10,
            showSizeChanger: true,
            showTotal: (total, range) =>
              `Showing ${range[0]}-${range[1]} of ${total} reviews`,
          }}
          locale={{
            emptyText: (
              <Empty
                image={Empty.PRESENTED_IMAGE_SIMPLE}
                description="No buyer reviews match your filters"
              />
            ),
          }}
          columns={[
            {
              title: 'Produce Item',
              render: (_, r) => (
                <div>
                  <Typography.Text strong style={{ display: 'block' }}>
                    {r.produceTitle || r.produceId.slice(0, 8)}
                  </Typography.Text>
                  <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                    Store: {r.sellerStoreName || '-'}
                  </Typography.Text>
                </div>
              ),
            },
            {
              title: 'Buyer',
              render: (_, r) => (
                <div>
                  <Typography.Text strong style={{ display: 'block', fontSize: 13 }}>
                    {r.userName || 'Verified Buyer'}
                  </Typography.Text>
                  <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                    {r.userEmail || r.userId.slice(0, 8)}
                  </Typography.Text>
                </div>
              ),
            },
            {
              title: 'Rating',
              dataIndex: 'rating',
              sorter: (a, b) => a.rating - b.rating,
              render: (rating: number) => (
                <Space size={6}>
                  <Rate disabled value={rating} style={{ fontSize: 13 }} />
                  <Tag
                    color={
                      rating >= 4 ? 'success' : rating === 3 ? 'warning' : 'error'
                    }
                  >
                    {rating}★
                  </Tag>
                </Space>
              ),
            },
            {
              title: 'Comment',
              dataIndex: 'comment',
              width: 360,
              render: (comment: string) =>
                comment ? (
                  <Typography.Paragraph
                    style={{ marginBottom: 0, maxWidth: 360 }}
                    ellipsis={{ rows: 2, expandable: true, symbol: 'more' }}
                  >
                    {comment}
                  </Typography.Paragraph>
                ) : (
                  <Typography.Text type="secondary">No written comment</Typography.Text>
                ),
            },
            {
              title: 'Submitted',
              dataIndex: 'createdAt',
              sorter: (a, b) =>
                new Date(a.createdAt).getTime() - new Date(b.createdAt).getTime(),
              defaultSortOrder: 'descend',
              render: (v: string) => new Date(v).toLocaleString(),
            },
            {
              title: 'Moderation',
              fixed: 'right',
              render: (_, r) => (
                <Popconfirm
                  title="Delete this buyer review?"
                  description="Removes abusive or invalid review and recalculates the product's average rating."
                  okText="Delete Review"
                  okButtonProps={{ danger: true }}
                  onConfirm={() => deleteMutation.mutate(r)}
                >
                  <Button
                    size="small"
                    danger
                    icon={<DeleteOutlined />}
                    loading={deletingId === r.id}
                  >
                    Delete
                  </Button>
                </Popconfirm>
              ),
            },
          ]}
        />
      </Card>
    </div>
  )
}
