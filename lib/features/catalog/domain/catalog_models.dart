class CategoryModel {
  final String id;
  final String name;
  final String? code;
  final String? iconUrl;
  final String? description;

  const CategoryModel({
    required this.id,
    required this.name,
    this.code,
    this.iconUrl,
    this.description,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['id']?.toString() ?? '',
      name: json['name'] ?? '',
      code: json['code'],
      iconUrl: json['iconUrl'],
      description: json['description'],
    );
  }
}

class ItemModel {
  final String id;
  final String categoryId;
  final String? categoryName;
  final String name;
  final String? code;
  final String? description;
  final bool selectable;
  final bool inspectionSupported;
  final bool mandatoryHighValueInspection;
  final String pricingRegime;
  final double? annualDepreciationRate;

  const ItemModel({
    required this.id,
    required this.categoryId,
    this.categoryName,
    required this.name,
    this.code,
    this.description,
    this.selectable = true,
    this.inspectionSupported = true,
    this.mandatoryHighValueInspection = true,
    this.pricingRegime = 'STANDARD_DEPRECIATION',
    this.annualDepreciationRate,
  });

  factory ItemModel.fromJson(Map<String, dynamic> json) {
    final categoryObj = json['category'];
    final resolvedCategoryId =
        json['categoryId']?.toString() ??
        (categoryObj is Map ? categoryObj['id']?.toString() : null) ??
        '';
    final resolvedCategoryName =
        json['categoryName']?.toString() ??
        (categoryObj is Map ? categoryObj['name']?.toString() : null);
    return ItemModel(
      id: json['id']?.toString() ?? '',
      categoryId: resolvedCategoryId,
      categoryName: resolvedCategoryName,
      name: json['name']?.toString() ?? '',
      code: json['code']?.toString(),
      description: json['description']?.toString(),
      selectable: json['selectable'] != false,
      inspectionSupported: json['inspectionSupported'] != false,
      mandatoryHighValueInspection:
          json['mandatoryHighValueInspection'] != false,
      pricingRegime:
          (json['pricingRegime'] ?? 'STANDARD_DEPRECIATION').toString(),
      annualDepreciationRate: (json['annualDepreciationRate'] as num?)
          ?.toDouble(),
    );
  }
}
