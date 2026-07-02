enum UserRole {
  admin,
  salesAgent,
  projectManager,
  teamMember,
  supportAgent,
  client,
  referralPartner,
}

extension UserRoleX on UserRole {
  String get storageValue {
    return switch (this) {
      UserRole.admin => 'admin',
      UserRole.salesAgent => 'sales_agent',
      UserRole.projectManager => 'project_manager',
      UserRole.teamMember => 'team_member',
      UserRole.supportAgent => 'support_agent',
      UserRole.client => 'client',
      UserRole.referralPartner => 'referral_partner',
    };
  }

  String get label {
    return switch (this) {
      UserRole.admin => 'Admin',
      UserRole.salesAgent => 'Sales Agent',
      UserRole.projectManager => 'Project Manager',
      UserRole.teamMember => 'Team Member',
      UserRole.supportAgent => 'Support Agent',
      UserRole.client => 'Customer',
      UserRole.referralPartner => 'Referral Partner',
    };
  }

  String get dashboardRoute {
    return switch (this) {
      UserRole.admin => '/admin/dashboard',
      UserRole.salesAgent => '/sales/dashboard',
      UserRole.projectManager => '/team/dashboard',
      UserRole.teamMember => '/team/dashboard',
      UserRole.supportAgent => '/team/dashboard',
      UserRole.client => '/client/dashboard',
      UserRole.referralPartner => '/partner/dashboard',
    };
  }

  bool get isInternal {
    return switch (this) {
      UserRole.admin ||
      UserRole.salesAgent ||
      UserRole.projectManager ||
      UserRole.teamMember ||
      UserRole.supportAgent => true,
      UserRole.client || UserRole.referralPartner => false,
    };
  }

  static UserRole fromStorageValue(String? value) {
    return switch (value) {
      'sales_agent' => UserRole.salesAgent,
      'project_manager' => UserRole.projectManager,
      'team_member' => UserRole.teamMember,
      'support_agent' => UserRole.supportAgent,
      'client' => UserRole.client,
      'referral_partner' => UserRole.referralPartner,
      _ => UserRole.admin,
    };
  }
}

abstract final class RouteGuards {
  static bool canAccess({required String path, required UserRole role}) {
    if (role == UserRole.admin) return true;

    if (path.startsWith('/admin') ||
        path.startsWith('/analytics') ||
        path.startsWith('/settings/company')) {
      return role == UserRole.admin;
    }

    if (path == '/team-management/new' || path == '/team-management/roles') {
      return role == UserRole.admin;
    }

    if (path.startsWith('/team-management')) {
      return role == UserRole.admin || role == UserRole.projectManager;
    }

    if (path.startsWith('/sales')) {
      return role == UserRole.salesAgent;
    }

    if (path.startsWith('/partner') || path.startsWith('/referrals')) {
      return role == UserRole.referralPartner;
    }

    if (path.startsWith('/client')) {
      return role == UserRole.client;
    }

    if (path.startsWith('/team')) {
      return role.isInternal;
    }

    if (path.startsWith('/leads') || path.startsWith('/proposals')) {
      return role == UserRole.salesAgent;
    }

    if (path.startsWith('/clients')) {
      return role.isInternal;
    }

    if (path.startsWith('/contracts')) {
      return role.isInternal || role == UserRole.client;
    }

    if (path.startsWith('/learning')) {
      return role.isInternal || role == UserRole.client;
    }

    if (path == '/ai') {
      return role == UserRole.admin || role == UserRole.salesAgent;
    }

    if (path == '/ai/assistant') {
      return role == UserRole.admin ||
          role == UserRole.projectManager ||
          role == UserRole.teamMember ||
          role == UserRole.supportAgent;
    }

    if (path == '/ai/automations') {
      return role == UserRole.admin ||
          role == UserRole.salesAgent ||
          role == UserRole.projectManager ||
          role == UserRole.supportAgent;
    }

    if (path == '/projects/new' ||
        path.startsWith('/projects/') && path.endsWith('/milestones')) {
      if (path == '/projects/new') {
        return role == UserRole.projectManager || role == UserRole.client;
      }
      return role == UserRole.projectManager;
    }

    if (path == '/tasks/new') {
      return role == UserRole.projectManager ||
          role == UserRole.teamMember ||
          role == UserRole.supportAgent;
    }

    if (path.startsWith('/projects') || path.startsWith('/tasks')) {
      return role == UserRole.projectManager ||
          role == UserRole.teamMember ||
          role == UserRole.supportAgent ||
          role == UserRole.client;
    }

    if (path.startsWith('/files')) {
      return role == UserRole.projectManager ||
          role == UserRole.teamMember ||
          role == UserRole.client;
    }

    if (path == '/support/new') {
      return role == UserRole.client;
    }

    if (path.startsWith('/support')) {
      return role == UserRole.supportAgent || role == UserRole.client;
    }

    if (path == '/invoices/new') {
      return false;
    }

    if (path.startsWith('/invoices/') && path.endsWith('/payment')) {
      return role == UserRole.client;
    }

    if (path.startsWith('/invoices')) {
      return role == UserRole.client;
    }

    if (path.startsWith('/payments')) {
      return role == UserRole.client;
    }

    return true;
  }
}
