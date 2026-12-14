enum AppDesignStyle { luxury, minimal, modern }

extension AppDesignStyleExtension on AppDesignStyle {
  String get title {
    switch (this) {
      case AppDesignStyle.luxury:
        return 'Luxury Fintech';
      case AppDesignStyle.minimal:
        return 'Apple-style Minimal';
      case AppDesignStyle.modern:
        return 'Modern Business Pro';
    }
  }

  String get description {
    switch (this) {
      case AppDesignStyle.luxury:
        return 'Elegant gradients and premium surfaces';
      case AppDesignStyle.minimal:
        return 'Clean, simple and distraction-free';
      case AppDesignStyle.modern:
        return 'Vibrant, productive and data-focused';
    }
  }

  double get cardRadius {
    switch (this) {
      case AppDesignStyle.luxury:
        return 28;
      case AppDesignStyle.minimal:
        return 22;
      case AppDesignStyle.modern:
        return 20;
    }
  }

  double get buttonRadius {
    switch (this) {
      case AppDesignStyle.luxury:
        return 20;
      case AppDesignStyle.minimal:
        return 100;
      case AppDesignStyle.modern:
        return 16;
    }
  }

  double get inputRadius {
    switch (this) {
      case AppDesignStyle.luxury:
        return 18;
      case AppDesignStyle.minimal:
        return 14;
      case AppDesignStyle.modern:
        return 16;
    }
  }
}
