enum BusinessType {
  retail,
  wholesale,
  manufacturing,
  services,
  restaurant,
  ecommerce,
  distribution,
  construction,
  healthcare,
  education,
  professional,
  other;

  String get label => switch (this) {
    BusinessType.retail => 'Retail',
    BusinessType.wholesale => 'Wholesale',
    BusinessType.manufacturing => 'Manufacturing',
    BusinessType.services => 'Services',
    BusinessType.restaurant => 'Restaurant & Food',
    BusinessType.ecommerce => 'E-commerce',
    BusinessType.distribution => 'Distribution',
    BusinessType.construction => 'Construction',
    BusinessType.healthcare => 'Healthcare',
    BusinessType.education => 'Education',
    BusinessType.professional => 'Professional Services',
    BusinessType.other => 'Other',
  };

  String get value => name;

  static BusinessType fromValue(String value) {
    return BusinessType.values.firstWhere(
      (type) => type.value == value,
      orElse: () => BusinessType.other,
    );
  }
}
