/// Where finished files go (George, 0.4.0): video and audio apart, and inside
/// each one folder per platform (YouTube, Instagram...).
library;

const _known = {
  'youtube.com': 'YouTube',
  'youtu.be': 'YouTube',
  'instagram.com': 'Instagram',
  'tiktok.com': 'TikTok',
  'facebook.com': 'Facebook',
  'fb.watch': 'Facebook',
  'x.com': 'X',
  'twitter.com': 'X',
  'soundcloud.com': 'SoundCloud',
  'vimeo.com': 'Vimeo',
  'dailymotion.com': 'Dailymotion',
  'reddit.com': 'Reddit',
  'twitch.tv': 'Twitch',
  'pinterest.com': 'Pinterest',
  'snapchat.com': 'Snapchat',
  'telegram.org': 'Telegram',
  't.me': 'Telegram',
};

/// The platform folder for a link: a known name, or the site's own name
/// ("example.com" → "Example"). Null when the link has no host.
String? platformFolder(String? url) {
  if (url == null) return null;
  final host = Uri.tryParse(url)?.host.toLowerCase();
  if (host == null || host.isEmpty) return null;
  for (final e in _known.entries) {
    if (host == e.key || host.endsWith('.${e.key}')) return e.value;
  }
  final parts = host
      .split('.')
      .where((s) => s.isNotEmpty && s != 'www' && s != 'm')
      .toList();
  if (parts.isEmpty) return null;
  final name = parts.length >= 2 ? parts[parts.length - 2] : parts.first;
  if (RegExp(r'^\d+$').hasMatch(name)) return null; // a bare IP
  return safeFolderName(name[0].toUpperCase() + name.substring(1));
}

/// A name that is safe as one folder on Android and Windows.
String safeFolderName(String s) {
  final out = s
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '')
      .replaceAll(RegExp(r'^[. ]+|[. ]+$'), '')
      .trim();
  return out.isEmpty ? 'Shelf' : (out.length > 60 ? out.substring(0, 60) : out);
}

/// Folders under a custom root, by kind.
const customKindFolders = {
  'video': 'Videos',
  'audio': 'Audio',
  'image': 'Images',
  'file': 'Files',
};
