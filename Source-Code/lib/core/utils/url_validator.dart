/// Client-side URL validation for target website scanning and API URLs.
class UrlValidator {
  UrlValidator._();

  static String? validateTargetUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return 'Enter a website URL to scan.';
    }
    final normalized = normalizeUrl(raw);
    final uri = Uri.tryParse(normalized);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return 'Enter a valid http:// or https:// website URL.';
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      return 'Only http:// and https:// URLs are supported.';
    }
    if (uri.userInfo.isNotEmpty) {
      return 'URLs with embedded credentials are not allowed.';
    }
    if (!uri.host.contains('.') && uri.host != 'localhost') {
      return 'Enter a complete domain name (e.g., https://example.com).';
    }
    return null;
  }

  static String? validateApiBaseUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return 'Enter your AccessAudit FastAPI backend URL.';
    }
    final trimmed = raw.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty) {
      return 'API URL must start with http:// or https:// and include a host.';
    }
    return null;
  }

  static String normalizeUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return trimmed;
    if (trimmed.contains('://')) return trimmed;
    return 'https://$trimmed';
  }
}
