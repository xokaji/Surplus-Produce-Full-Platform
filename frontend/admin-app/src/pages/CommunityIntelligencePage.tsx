import {
  Alert,
  Button,
  Card,
  Col,
  Input,
  Row,
  Select,
  Space,
  Statistic,
  Table,
  Tag,
  Typography,
} from "antd";
import { useQuery } from "@tanstack/react-query";
import { useEffect, useMemo, useState } from "react";
import {
  CarOutlined,
  DownloadOutlined,
  FilePdfOutlined,
  ShopOutlined,
  ShoppingCartOutlined,
  TeamOutlined,
} from "@ant-design/icons";
import { useAuth } from "../auth/AuthContext";
import { getCommunityAnalytics } from "../api/analytics";
import type { CommunityAnalytics } from "../api/analytics";

type DaysFilter = 7 | 30 | 90;

type CommunitySection =
  | "demand"
  | "supply-gaps"
  | "areas"
  | "sellers"
  | "delivery";

type SectionToolsProps = {
  value: string;
  options: { label: string; value: string }[];
  onChange: (value: string) => void;
  search: string;
  onSearch: (value: string) => void;
  onExport: () => void;
};

function exportCsv(filename: string, rows: Record<string, unknown>[]) {
  if (rows.length === 0) return;
  const headers = Object.keys(rows[0]);
  const csv = [
    headers,
    ...rows.map((row) => headers.map((header) => row[header] ?? "")),
  ]
    .map((row) =>
      row.map((value) => `"${String(value).replaceAll('"', '""')}"`).join(","),
    )
    .join("\r\n");
  const blob = new Blob([csv], { type: "text/csv;charset=utf-8;" });
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = filename;
  link.click();
  URL.revokeObjectURL(url);
}

function SectionTools({
  value,
  options,
  onChange,
  search,
  onSearch,
  onExport,
}: SectionToolsProps) {
  return (
    <Space wrap>
      <Select
        value={value}
        options={options}
        onChange={onChange}
        style={{ minWidth: 180 }}
      />
      <Input.Search
        allowClear
        value={search}
        onChange={(event) => onSearch(event.target.value)}
        placeholder="Filter rows"
        style={{ width: 190 }}
      />
      <Button icon={<DownloadOutlined />} onClick={onExport}>
        Excel CSV
      </Button>
    </Space>
  );
}

function titleFor(section: CommunitySection) {
  switch (section) {
    case "demand":
      return "Most Demanded Produce";
    case "supply-gaps":
      return "Supply Gaps";
    case "areas":
      return "Area Activity";
    case "sellers":
      return "Seller Activity";
    case "delivery":
      return "Delivery Activity";
  }
}

function subtitleFor(section: CommunitySection) {
  if (section === "areas")
    return "City/area activity only; the current database does not contain a formal division field.";
  if (section === "demand")
    return "Demand volume, reach, stock context, and price from order records.";
  if (section === "supply-gaps")
    return "Products where recorded demand exceeds currently available stock.";
  if (section === "sellers")
    return "Store reach, listings, stock, sales volume, and order value.";
  return "Fulfillment demand, driver-search pressure, distance, and delivery fees.";
}

// ── Section-specific summary stat cards ────────────────────────────────────

function SummaryCards({
  section,
  data,
  loading,
}: {
  section: CommunitySection;
  data: CommunityAnalytics | undefined;
  loading: boolean;
}) {
  if (section === "areas") {
    const areas = data?.areaActivity ?? [];
    const totalAreas = areas.length;
    const totalOrders = areas.reduce((s, r) => s + r.orderCount, 0);
    const totalBuyers = areas.reduce((s, r) => s + r.buyerCount, 0);
    const totalStores = areas.reduce((s, r) => s + r.sellerStoreCount, 0);

    return (
      <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
        <Col xs={24} sm={6}>
          <Card loading={loading}>
            <Statistic
              title="Areas"
              value={totalAreas}
              prefix={<TeamOutlined />}
            />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading}>
            <Statistic
              title="Total Orders"
              value={totalOrders}
              prefix={<ShoppingCartOutlined />}
            />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading}>
            <Statistic
              title="Total Buyers"
              value={totalBuyers}
              prefix={<TeamOutlined />}
            />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading}>
            <Statistic
              title="Seller Stores"
              value={totalStores}
              prefix={<ShopOutlined />}
            />
          </Card>
        </Col>
      </Row>
    );
  }

  if (section === "sellers") {
    const sellers = data?.sellerActivity ?? [];
    const totalStores = sellers.length;
    const totalListings = sellers.reduce((s, r) => s + r.listingCount, 0);
    const totalOrders = sellers.reduce((s, r) => s + r.orderCount, 0);
    const totalValue = sellers.reduce((s, r) => s + r.orderValue, 0);

    return (
      <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
        <Col xs={24} sm={6}>
          <Card loading={loading}>
            <Statistic
              title="Seller Stores"
              value={totalStores}
              prefix={<ShopOutlined />}
            />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading}>
            <Statistic title="Total Listings" value={totalListings} />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading}>
            <Statistic
              title="Total Orders"
              value={totalOrders}
              prefix={<ShoppingCartOutlined />}
            />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading}>
            <Statistic
              title="Total Order Value"
              value={totalValue}
              precision={2}
              prefix="LKR "
            />
          </Card>
        </Col>
      </Row>
    );
  }

  if (section === "delivery") {
    const delivery = data?.deliveryActivity ?? [];
    const totalDelivery = delivery.reduce((s, r) => s + r.deliveryOrders, 0);
    const totalDelivered = delivery.reduce((s, r) => s + r.deliveredOrders, 0);
    const avgDist =
      delivery.length > 0
        ? delivery.reduce((s, r) => s + r.averageDistanceKm, 0) /
          delivery.length
        : 0;
    const totalFees = delivery.reduce((s, r) => s + r.deliveryFees, 0);

    return (
      <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
        <Col xs={24} sm={6}>
          <Card loading={loading}>
            <Statistic
              title="Delivery Orders"
              value={totalDelivery}
              prefix={<CarOutlined />}
            />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading}>
            <Statistic title="Delivered" value={totalDelivered} />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading}>
            <Statistic
              title="Avg Distance"
              value={avgDist}
              precision={2}
              suffix=" km"
            />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading}>
            <Statistic
              title="Total Delivery Fees"
              value={totalFees}
              precision={2}
              prefix="LKR "
            />
          </Card>
        </Col>
      </Row>
    );
  }

  if (section === "supply-gaps") {
    const gaps = data?.supplyGaps ?? [];
    const totalGaps = gaps.length;
    const totalShortage = gaps.reduce((s, r) => s + r.gapScore, 0);
    const totalAffected = gaps.reduce((s, r) => s + r.affectedBuyerCount, 0);

    return (
      <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
        <Col xs={24} sm={8}>
          <Card loading={loading}>
            <Statistic title="Supply Gaps" value={totalGaps} />
          </Card>
        </Col>
        <Col xs={24} sm={8}>
          <Card loading={loading}>
            <Statistic
              title="Total Shortage"
              value={Number(totalShortage).toFixed(1)}
            />
          </Card>
        </Col>
        <Col xs={24} sm={8}>
          <Card loading={loading}>
            <Statistic
              title="Affected Buyers"
              value={totalAffected}
              prefix={<TeamOutlined />}
            />
          </Card>
        </Col>
      </Row>
    );
  }

  // demand (default)
  return (
    <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
      <Col xs={24} sm={8}>
        <Card loading={loading}>
          <Statistic
            title="Orders"
            value={data?.totalOrders ?? 0}
            prefix={<ShoppingCartOutlined />}
          />
        </Card>
      </Col>
      <Col xs={24} sm={8}>
        <Card loading={loading}>
          <Statistic
            title="Active Buyers"
            value={data?.activeBuyers ?? 0}
            prefix={<TeamOutlined />}
          />
        </Card>
      </Col>
      <Col xs={24} sm={8}>
        <Card loading={loading}>
          <Statistic
            title="Order Value"
            value={data?.orderValue ?? 0}
            precision={2}
            prefix="LKR "
          />
        </Card>
      </Col>
    </Row>
  );
}

function CommunityTable({
  section,
  data,
  loading,
  search,
  sort,
  onSort,
  onSearch,
  days,
}: {
  section: CommunitySection;
  data: CommunityAnalytics;
  loading: boolean;
  search: string;
  sort: string;
  onSort: (value: string) => void;
  onSearch: (value: string) => void;
  days: DaysFilter;
}) {
  const result = useMemo(() => {
    if (section === "demand") {
      const rows = data.topDemandedProduce.filter((row) =>
        `${row.produceName} ${row.category}`
          .toLowerCase()
          .includes(search.toLowerCase()),
      );
      return rows.sort((a, b) =>
        sort === "buyers"
          ? b.buyerCount - a.buyerCount
          : sort === "orders"
            ? b.orderCount - a.orderCount
            : b.orderedQuantity - a.orderedQuantity,
      );
    }
    if (section === "supply-gaps") {
      const rows = data.supplyGaps.filter((row) =>
        `${row.produceName} ${row.category}`
          .toLowerCase()
          .includes(search.toLowerCase()),
      );
      return rows.sort((a, b) =>
        sort === "stock"
          ? a.availableQuantity - b.availableQuantity
          : sort === "buyers"
            ? b.affectedBuyerCount - a.affectedBuyerCount
            : b.gapScore - a.gapScore,
      );
    }
    if (section === "areas") {
      const rows = data.areaActivity.filter((row) =>
        row.area.toLowerCase().includes(search.toLowerCase()),
      );
      return rows.sort((a, b) =>
        sort === "buyers"
          ? b.buyerCount - a.buyerCount
          : b.orderCount - a.orderCount,
      );
    }
    if (section === "sellers") {
      const rows = data.sellerActivity.filter((row) =>
        `${row.storeName} ${row.city} ${row.district}`
          .toLowerCase()
          .includes(search.toLowerCase()),
      );
      return rows.sort((a, b) =>
        sort === "listings"
          ? b.listingCount - a.listingCount
          : sort === "stock"
            ? b.availableStock - a.availableStock
            : b.orderCount - a.orderCount,
      );
    }
    const rows = data.deliveryActivity.filter((row) =>
      row.area.toLowerCase().includes(search.toLowerCase()),
    );
    return rows.sort((a, b) =>
      sort === "fees"
        ? b.deliveryFees - a.deliveryFees
        : sort === "distance"
          ? b.averageDistanceKm - a.averageDistanceKm
          : b.deliveryOrders - a.deliveryOrders,
    );
  }, [data, search, section, sort]);

  const options =
    section === "demand"
      ? [
          { label: "Highest quantity", value: "quantity" },
          { label: "Most buyers", value: "buyers" },
          { label: "Most orders", value: "orders" },
        ]
      : section === "supply-gaps"
        ? [
            { label: "Largest gap", value: "gap" },
            { label: "Lowest stock", value: "stock" },
            { label: "Most affected buyers", value: "buyers" },
          ]
        : section === "areas"
          ? [
              { label: "Most orders", value: "orders" },
              { label: "Most buyers", value: "buyers" },
            ]
          : section === "sellers"
            ? [
                { label: "Most orders", value: "orders" },
                { label: "Most listings", value: "listings" },
                { label: "Most stock", value: "stock" },
              ]
            : [
                { label: "Most deliveries", value: "deliveries" },
                { label: "Highest fees", value: "fees" },
                { label: "Longest distance", value: "distance" },
              ];

  const exportRows = () =>
    exportCsv(
      `surplify-${section}-${days}days.csv`,
      result as unknown as Record<string, unknown>[],
    );

  let columns;
  if (section === "demand") {
    columns = [
      { title: "Produce", dataIndex: "produceName" },
      {
        title: "Category",
        dataIndex: "category",
        render: (value: string) => <Tag>{value}</Tag>,
      },
      { title: "Unit", dataIndex: "unit" },
      { title: "Ordered Qty", dataIndex: "orderedQuantity" },
      { title: "Orders", dataIndex: "orderCount" },
      { title: "Buyers", dataIndex: "buyerCount" },
      { title: "Available Stock", dataIndex: "availableQuantity" },
      {
        title: "Avg Price",
        dataIndex: "averagePrice",
        render: (value: number) => `LKR ${Number(value).toFixed(2)}`,
      },
    ];
  } else if (section === "supply-gaps") {
    columns = [
      { title: "Produce", dataIndex: "produceName" },
      { title: "Category", dataIndex: "category" },
      { title: "Unit", dataIndex: "unit" },
      { title: "Available Stock", dataIndex: "availableQuantity" },
      { title: "Ordered Qty", dataIndex: "orderedQuantity" },
      {
        title: "Shortage",
        dataIndex: "gapScore",
        render: (value: number, row: { unit: string }) => (
          <Typography.Text type="danger">
            {Number(value).toFixed(1)} {row.unit}
          </Typography.Text>
        ),
      },
      { title: "Sellers", dataIndex: "sellerCount" },
      { title: "Affected Buyers", dataIndex: "affectedBuyerCount" },
    ];
  } else if (section === "areas") {
    columns = [
      { title: "City / Area", dataIndex: "area" },
      { title: "Orders", dataIndex: "orderCount" },
      { title: "Buyers", dataIndex: "buyerCount" },
      { title: "Seller Stores", dataIndex: "sellerStoreCount" },
      { title: "Available Stock", dataIndex: "availableStock" },
      { title: "Completed", dataIndex: "completedOrders" },
      { title: "Delivery", dataIndex: "deliveryOrders" },
      { title: "Pickup", dataIndex: "pickupOrders" },
      { title: "Top Produce", dataIndex: "topProduce" },
    ];
  } else if (section === "sellers") {
    columns = [
      { title: "Store", dataIndex: "storeName" },
      { title: "City", dataIndex: "city" },
      { title: "District", dataIndex: "district" },
      {
        title: "Status",
        dataIndex: "status",
        render: (value: string) => (
          <Tag
            color={
              value === "Approved"
                ? "green"
                : value === "Pending"
                  ? "orange"
                  : "red"
            }
          >
            {value}
          </Tag>
        ),
      },
      { title: "Listings", dataIndex: "listingCount" },
      { title: "Available Stock", dataIndex: "availableStock" },
      { title: "Orders", dataIndex: "orderCount" },
      { title: "Sold Qty", dataIndex: "soldQuantity" },
      {
        title: "Order Value",
        dataIndex: "orderValue",
        render: (value: number) => `LKR ${Number(value).toFixed(2)}`,
      },
    ];
  } else {
    // delivery
    columns = [
      { title: "City / Area", dataIndex: "area" },
      { title: "Delivery Orders", dataIndex: "deliveryOrders" },
      { title: "Pickup Orders", dataIndex: "pickupOrders" },
      { title: "Delivered", dataIndex: "deliveredOrders" },
      { title: "Searching Driver", dataIndex: "searchingDriverOrders" },
      { title: "Driver Unavailable", dataIndex: "driverUnavailableOrders" },
      {
        title: "Avg Distance",
        dataIndex: "averageDistanceKm",
        render: (value: number) => `${Number(value).toFixed(2)} km`,
      },
      {
        title: "Delivery Fees",
        dataIndex: "deliveryFees",
        render: (value: number) => `LKR ${Number(value).toFixed(2)}`,
      },
      {
        title: "Problem Rate",
        dataIndex: "deliveryProblemRate",
        render: (value: number) => `${(Number(value) * 100).toFixed(1)}%`,
      },
    ];
  }

  return (
    <Card
      title={
        <div>
          <Typography.Text strong>{titleFor(section)}</Typography.Text>
          <br />
          <Typography.Text type="secondary" style={{ fontSize: 12 }}>
            {subtitleFor(section)}
          </Typography.Text>
        </div>
      }
      extra={
        <SectionTools
          value={sort}
          options={options}
          onChange={onSort}
          search={search}
          onSearch={onSearch}
          onExport={exportRows}
        />
      }
    >
      <Table<any>
        rowKey={(row) =>
          row.produceId ??
          row.storeId ??
          `${Object.values(row as object)
            .slice(0, 2)
            .join("-")}`
        }
        dataSource={result}
        loading={loading}
        columns={columns}
        scroll={{ x: "max-content" }}
        pagination={{ pageSize: 10 }}
      />
    </Card>
  );
}

function EvidencePanel({
  section,
  data,
}: {
  section: CommunitySection;
  data: CommunityAnalytics;
}) {
  if (section === "demand") {
    return (
      <Card title="Category demand trends" style={{ marginTop: 16 }}>
        <Table<any>
          rowKey="category"
          dataSource={data.categoryTrends}
          pagination={false}
          columns={[
            { title: "Category", dataIndex: "category" },
            { title: "Current Qty", dataIndex: "currentQuantity" },
            { title: "Previous Qty", dataIndex: "previousQuantity" },
            { title: "Change", dataIndex: "changeQuantity" },
            {
              title: "Change %",
              dataIndex: "changePercentage",
              render: (value: number) => `${Number(value).toFixed(1)}%`,
            },
            {
              title: "Trend",
              dataIndex: "trend",
              render: (value: string) => (
                <Tag
                  color={
                    value === "Increasing"
                      ? "green"
                      : value === "Decreasing"
                        ? "red"
                        : "default"
                  }
                >
                  {value}
                </Tag>
              ),
            },
          ]}
        />
      </Card>
    );
  }

  if (section === "supply-gaps") {
    return (
      <Card title="Production recommendations" style={{ marginTop: 16 }}>
        <Table<any>
          rowKey={(row) => `${row.area}-${row.produceName}`}
          dataSource={data.productionRecommendations}
          pagination={{ pageSize: 10 }}
          columns={[
            { title: "Area", dataIndex: "area" },
            { title: "Produce", dataIndex: "produceName" },
            {
              title: "Ordered",
              dataIndex: "orderedQuantity",
              render: (value: number, row: { unit: string }) =>
                `${value} ${row.unit}`,
            },
            {
              title: "Available",
              dataIndex: "availableQuantity",
              render: (value: number, row: { unit: string }) =>
                `${value} ${row.unit}`,
            },
            {
              title: "Shortage",
              dataIndex: "shortageQuantity",
              render: (value: number, row: { unit: string }) =>
                `${Number(value).toFixed(1)} ${row.unit}`,
            },
            { title: "Affected Buyers", dataIndex: "affectedBuyerCount" },
            { title: "Recommendation", dataIndex: "recommendation" },
            { title: "Reason", dataIndex: "reason" },
          ]}
        />
      </Card>
    );
  }

  if (section === "areas") {
    return (
      <Card title="Community support priorities" style={{ marginTop: 16 }}>
        <Table<any>
          rowKey="area"
          dataSource={data.supportPriorities}
          pagination={{ pageSize: 10 }}
          columns={[
            { title: "Area", dataIndex: "area" },
            {
              title: "Priority",
              dataIndex: "priority",
              render: (value: string) => (
                <Tag color={value === "High" ? "red" : "gold"}>{value}</Tag>
              ),
            },
            { title: "Shortage", dataIndex: "shortageQuantity" },
            { title: "Affected Buyers", dataIndex: "affectedBuyerCount" },
            { title: "Sellers", dataIndex: "sellerCount" },
            { title: "Delivery Problems", dataIndex: "deliveryProblemCount" },
          ]}
        />
      </Card>
    );
  }

  if (section === "sellers") {
    return (
      <Card title="Estimated surplus stock" style={{ marginTop: 16 }}>
        <Typography.Paragraph type="secondary">
          Estimated surplus equals current stock minus recent ordered quantity.
          It is not a confirmed waste report.
        </Typography.Paragraph>
        <Table<any>
          rowKey={(row) => `${row.storeId}-${row.produceId}`}
          dataSource={data.sellerSurplus}
          pagination={{ pageSize: 10 }}
          columns={[
            { title: "Store", dataIndex: "storeName" },
            { title: "City", dataIndex: "city" },
            { title: "Produce", dataIndex: "produceName" },
            { title: "Category", dataIndex: "category" },
            {
              title: "Available",
              dataIndex: "availableQuantity",
              render: (value: number, row: { unit: string }) =>
                `${value} ${row.unit}`,
            },
            { title: "Recent Ordered", dataIndex: "recentOrderedQuantity" },
            {
              title: "Est. Surplus",
              dataIndex: "estimatedSurplus",
              render: (value: number, row: { unit: string }) =>
                `${Number(value).toFixed(1)} ${row.unit}`,
            },
            {
              title: "Expiry",
              dataIndex: "expiryDate",
              render: (value: string) => new Date(value).toLocaleDateString(),
            },
          ]}
        />
      </Card>
    );
  }

  return null;
}

export function CommunityIntelligencePage({
  section,
}: {
  section: CommunitySection;
}) {
  const { idToken } = useAuth();
  const [days, setDays] = useState<DaysFilter>(30);
  const defaultSort = useMemo(() => {
    switch (section) {
      case "demand":
        return "quantity";
      case "supply-gaps":
        return "gap";
      case "areas":
        return "orders";
      case "sellers":
        return "orders";
      case "delivery":
        return "deliveries";
    }
  }, [section]);

  const [sort, setSort] = useState(defaultSort);
  const [search, setSearch] = useState("");

  useEffect(() => {
    setSort(defaultSort);
    setSearch("");
  }, [section, defaultSort]);

  const analyticsQuery = useQuery({
    queryKey: ["community-analytics", days],
    queryFn: () => getCommunityAnalytics(idToken!, days),
    enabled: Boolean(idToken),
  });
  const data = analyticsQuery.data;

  return (
    <div className="community-intelligence-page">
      <div
        style={{
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          gap: 16,
          marginBottom: 20,
          flexWrap: "wrap",
        }}
      >
        <div>
          <Typography.Title
            level={3}
            style={{ margin: 0, fontWeight: 800, color: "#1C281F" }}
          >
            {titleFor(section)}
          </Typography.Title>
          <Typography.Text style={{ color: "#606C62", fontSize: 13 }}>
            Community Intelligence
          </Typography.Text>
        </div>
        <Space wrap>
          <Select
            value={days}
            options={[
              { label: "7 days", value: 7 },
              { label: "30 days", value: 30 },
              { label: "90 days", value: 90 },
            ]}
            onChange={setDays}
          />
          <Button icon={<FilePdfOutlined />} onClick={() => window.print()}>
            PDF report
          </Button>
        </Space>
      </div>
      {analyticsQuery.isError && (
        <Alert
          type="error"
          showIcon
          message="Community analytics could not be loaded."
          description="Check the API connection and try again."
          style={{ marginBottom: 16 }}
        />
      )}

      {/* Section-specific summary cards */}
      <SummaryCards
        section={section}
        data={data}
        loading={analyticsQuery.isLoading}
      />

      {data && (
        <>
          <CommunityTable
            key={section}
            section={section}
            data={data}
            loading={analyticsQuery.isLoading}
            search={search}
            sort={sort}
            onSort={setSort}
            onSearch={setSearch}
            days={days}
          />
          <EvidencePanel key={section} section={section} data={data} />
        </>
      )}
    </div>
  );
}
