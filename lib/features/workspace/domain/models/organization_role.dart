enum OrganizationRole {
  owner,
  admin,
  manager,
  employee;

  String get label => switch (this) {
    OrganizationRole.owner => 'Owner',
    OrganizationRole.admin => 'Admin',
    OrganizationRole.manager => 'Manager',
    OrganizationRole.employee => 'Employee',
  };

  String get description => switch (this) {
    OrganizationRole.owner => 'Complete control over the business.',

    OrganizationRole.admin => 'Manage authorized business operations.',

    OrganizationRole.manager => 'Manage daily business activities.',

    OrganizationRole.employee => 'Access assigned business operations.',
  };

  String get value => name;

  bool get isOwner => this == OrganizationRole.owner;

  bool get isAdmin => this == OrganizationRole.admin;

  bool get isManager => this == OrganizationRole.manager;

  bool get isEmployee => this == OrganizationRole.employee;

  static OrganizationRole fromValue(String value) {
    return OrganizationRole.values.firstWhere(
      (role) => role.value == value,
      orElse: () => throw const FormatException('Invalid organization role.'),
    );
  }
}
