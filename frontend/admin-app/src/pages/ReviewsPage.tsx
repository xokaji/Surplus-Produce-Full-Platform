import { Select, Table, Typography } from 'antd'
import { useQuery } from '@tanstack/react-query'
import { useMemo, useState } from 'react'
import { useAuth } from '../auth/AuthContext'
import { getAllProduce } from '../api/produce'
import { getReviewsByProduce } from '../api/reviews'
import type { Produce, Review } from '../api/types'

export function ReviewsPage() {
  const { idToken } = useAuth()
  if (!idToken) throw new Error('Missing auth token')

  const [produceId, setProduceId] = useState<string | null>(null)

  const produceQuery = useQuery({
    queryKey: ['produce'],
    queryFn: () => getAllProduce(idToken),
  })

  const reviewsQuery = useQuery({
    queryKey: ['reviews', produceId],
    queryFn: () => getReviewsByProduce(idToken, produceId!),
    enabled: !!produceId,
  })

  const produce = useMemo(() => produceQuery.data ?? [], [produceQuery.data])
  const options = useMemo(
    () =>
      produce.map((p: Produce) => ({
        label: p.title,
        value: p.id,
      })),
    [produce],
  )

  const reviews = reviewsQuery.data ?? []

  return (
    <div>
      <Typography.Title level={3} style={{ marginTop: 0 }}>
        Reviews
      </Typography.Title>

      <div
        style={{
          display: 'flex',
          gap: 12,
          alignItems: 'center',
          marginBottom: 12,
        }}
      >
        <Typography.Text>Select produce:</Typography.Text>
        <Select
          style={{ width: 420 }}
          loading={produceQuery.isLoading}
          options={options}
          value={produceId}
          onChange={setProduceId}
          placeholder="Choose a produce item"
          showSearch
          optionFilterProp="label"
        />
      </div>

      <Table<Review>
        rowKey={(r) => r.id}
        loading={reviewsQuery.isLoading}
        dataSource={reviews}
        columns={[
          { title: 'Rating', dataIndex: 'rating' },
          { title: 'Comment', dataIndex: 'comment' },
          { title: 'UserId', dataIndex: 'userId' },
          {
            title: 'Created',
            dataIndex: 'createdAt',
            render: (v) => new Date(v).toLocaleString(),
          },
        ]}
      />
    </div>
  )
}
