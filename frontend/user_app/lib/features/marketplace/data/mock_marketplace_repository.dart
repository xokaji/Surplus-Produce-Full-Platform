import '../domain/marketplace_product.dart';

class MockMarketplaceRepository {
  const MockMarketplaceRepository();

  List<String> getCategories() {
    return const [
      'All',
      'Vegetables',
      'Fruits',
      'Dairy',
      'Bakery',
      'Grains',
    ];
  }

  List<MarketplaceProduct> getProducts() {
    return const [
      MarketplaceProduct(
        id: 'p1',
        title: 'Fresh Tomatoes',
        category: 'Vegetables',
        price: 320.00,
        unit: 'kg',
        rating: 4.7,
        reviews: 89,
        location: 'Colombo',
        inStock: true,
        isOrganic: true,
        imageUrl:
            'https://images.unsplash.com/photo-1546470427-e8e5c2b6d5f4?auto=format&fit=crop&w=900&q=80',
      ),
      MarketplaceProduct(
        id: 'p2',
        title: 'Green Cucumbers',
        category: 'Vegetables',
        price: 250.00,
        unit: 'kg',
        rating: 4.5,
        reviews: 64,
        location: 'Gampaha',
        inStock: true,
        isOrganic: false,
        imageUrl:
            'https://images.unsplash.com/photo-1604977042946-1eecc30f269e?auto=format&fit=crop&w=900&q=80',
      ),
      MarketplaceProduct(
        id: 'p3',
        title: 'Ripe Bananas',
        category: 'Fruits',
        price: 280.00,
        unit: 'kg',
        rating: 4.8,
        reviews: 112,
        location: 'Kandy',
        inStock: true,
        isOrganic: true,
        imageUrl:
            'https://images.unsplash.com/photo-1571771894821-ce9b6c11b08e?auto=format&fit=crop&w=900&q=80',
      ),
      MarketplaceProduct(
        id: 'p4',
        title: 'Red Apples',
        category: 'Fruits',
        price: 780.00,
        unit: 'kg',
        rating: 4.6,
        reviews: 53,
        location: 'Nuwara Eliya',
        inStock: true,
        isOrganic: false,
        imageUrl:
            'https://images.unsplash.com/photo-1567306226416-28f0efdc88ce?auto=format&fit=crop&w=900&q=80',
      ),
      MarketplaceProduct(
        id: 'p5',
        title: 'Farm Fresh Milk',
        category: 'Dairy',
        price: 420.00,
        unit: 'L',
        rating: 4.4,
        reviews: 47,
        location: 'Matale',
        inStock: true,
        isOrganic: false,
        imageUrl:
            'https://images.unsplash.com/photo-1563636619-e9143da7973b?auto=format&fit=crop&w=900&q=80',
      ),
      MarketplaceProduct(
        id: 'p6',
        title: 'Whole Wheat Bread',
        category: 'Bakery',
        price: 230.00,
        unit: 'pc',
        rating: 4.3,
        reviews: 35,
        location: 'Negombo',
        inStock: false,
        isOrganic: false,
        imageUrl:
            'https://images.unsplash.com/photo-1509440159596-0249088772ff?auto=format&fit=crop&w=900&q=80',
      ),
      MarketplaceProduct(
        id: 'p7',
        title: 'Brown Rice',
        category: 'Grains',
        price: 390.00,
        unit: 'kg',
        rating: 4.7,
        reviews: 78,
        location: 'Anuradhapura',
        inStock: true,
        isOrganic: true,
        imageUrl:
            'https://images.unsplash.com/photo-1586201375761-83865001e31c?auto=format&fit=crop&w=900&q=80',
      ),
      MarketplaceProduct(
        id: 'p8',
        title: 'Carrots',
        category: 'Vegetables',
        price: 350.00,
        unit: 'kg',
        rating: 4.2,
        reviews: 29,
        location: 'Badulla',
        inStock: true,
        isOrganic: false,
        imageUrl:
            'https://images.unsplash.com/photo-1445282768818-728615cc910a?auto=format&fit=crop&w=900&q=80',
      ),
    ];
  }
}
