"""Strict URL validation and SSRF protection for target scans."""

from __future__ import annotations

import ipaddress
import socket
from urllib.parse import urlparse


class UrlValidationError(ValueError):
    """Raised when a scan URL is invalid or blocked by SSRF protections."""


BLOCKED_HOSTNAMES = frozenset(
    {
        "localhost",
        "localhost.localdomain",
        "metadata.google.internal",
        "metadata",
    }
)


def _is_ip_blocked(
    ip: ipaddress.IPv4Address | ipaddress.IPv6Address,
    *,
    allow_loopback: bool = False,
) -> bool:
    """Return True if an IP address belongs to a restricted range."""
    if ip.is_loopback:
        return not allow_loopback
    return (
        ip.is_private
        or ip.is_link_local
        or ip.is_multicast
        or ip.is_reserved
        or ip.is_unspecified
    )


def validate_scan_url(
    raw_url: str,
    *,
    allow_loopback: bool = False,
    resolve_dns: bool = True,
) -> str:
    """Validate and normalize a target website URL.

    Enforces http/https only, forbids embedded credentials, and resolves DNS
    to block loopback, RFC1918 private, link-local, metadata, multicast,
    reserved, and unspecified IP ranges.
    """
    if not raw_url or not raw_url.strip():
        raise UrlValidationError("Please enter a website URL.")

    candidate = raw_url.strip()
    if "://" not in candidate:
        candidate = f"https://{candidate}"

    parsed = urlparse(candidate)
    if parsed.scheme.lower() not in {"http", "https"}:
        raise UrlValidationError("Only http:// and https:// URLs are supported.")

    if not parsed.hostname:
        raise UrlValidationError("The URL must include a valid hostname.")

    if parsed.username or parsed.password:
        raise UrlValidationError("URLs containing embedded credentials are not allowed.")

    hostname = parsed.hostname.lower().rstrip(".")
    if hostname in BLOCKED_HOSTNAMES and not allow_loopback:
        raise UrlValidationError(f"Scanning restricted host '{hostname}' is not allowed.")

    if hostname.endswith(".local") or hostname.endswith(".internal"):
        if not allow_loopback:
            raise UrlValidationError(f"Scanning internal host '{hostname}' is not allowed.")

    # Direct IP literal check
    try:
        ip = ipaddress.ip_address(hostname)
    except ValueError:
        ip = None

    if ip is not None:
        if _is_ip_blocked(ip, allow_loopback=allow_loopback):
            raise UrlValidationError(
                f"Scanning restricted IP address '{ip}' is blocked for security."
            )
    elif resolve_dns:
        try:
            addr_infos = socket.getaddrinfo(
                hostname,
                parsed.port or (443 if parsed.scheme.lower() == "https" else 80),
                type=socket.SOCK_STREAM,
            )
        except socket.gaierror as exc:
            raise UrlValidationError(f"Could not resolve hostname '{hostname}'.") from exc

        if not addr_infos:
            raise UrlValidationError(f"No DNS records found for '{hostname}'.")

        for info in addr_infos:
            ip_str = info[4][0]
            try:
                resolved_ip = ipaddress.ip_address(ip_str)
            except ValueError:
                continue
            if _is_ip_blocked(resolved_ip, allow_loopback=allow_loopback):
                raise UrlValidationError(
                    f"Hostname '{hostname}' resolves to a restricted address and was blocked."
                )

    return candidate


def is_request_url_safe(url: str, *, allow_loopback: bool = False) -> bool:
    """Check whether an outbound Playwright subresource/redirect URL is safe."""
    parsed = urlparse(url)
    scheme = parsed.scheme.lower()
    if scheme in {"data", "blob", "about"}:
        return True
    if scheme not in {"http", "https"}:
        return False
    try:
        validate_scan_url(url, allow_loopback=allow_loopback, resolve_dns=True)
        return True
    except UrlValidationError:
        return False
