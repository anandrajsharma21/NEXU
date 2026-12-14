enum MembershipStatus {
  active,
  invited,
  suspended,
  removed;

  String get label => switch (this) {
    MembershipStatus.active => 'Active',
    MembershipStatus.invited => 'Invited',
    MembershipStatus.suspended => 'Suspended',
    MembershipStatus.removed => 'Removed',
  };

  String get value => name;

  bool get isActive => this == MembershipStatus.active;

  bool get isInvited => this == MembershipStatus.invited;

  bool get isSuspended => this == MembershipStatus.suspended;

  bool get isRemoved => this == MembershipStatus.removed;

  static MembershipStatus fromValue(String value) {
    return MembershipStatus.values.firstWhere(
      (status) => status.value == value,
      orElse: () => throw const FormatException('Invalid membership status.'),
    );
  }
}
