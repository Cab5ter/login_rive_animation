class Product {
  const Product({
    required this.name,
    required this.price,
    required this.stock,
    this.category,
  });

  final String name;
  final double price;
  final int stock;
  final String? category;

  factory Product.fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    final price = json['price'];
    final stock = json['stock'];
    final category = json['category'];
    if (name is! String || price is! num || stock is! int) {
      throw const FormatException('El producto tiene un formato inválido.');
    }
    return Product(
      name: name,
      price: price.toDouble(),
      stock: stock,
      category: category is Map<String, dynamic>
          ? category['category'] as String?
          : null,
    );
  }
}
