import '../../shared/models/wifi_network.dart';

class ChannelOccupancy {
  const ChannelOccupancy({
    required this.channel,
    required this.frequencyMhz,
    required this.interference,
    required this.overlapCount,
    required this.networks,
    required this.penalty,
  });

  final int channel;
  final int frequencyMhz;
  final double interference;
  final int overlapCount;
  final List<WifiNetwork> networks;
  final double penalty;

  double get score => interference + penalty;
}

class ChannelAnalysis {
  const ChannelAnalysis({
    required this.band,
    required this.channels,
    required this.recommended,
    required this.maxScore,
    required this.networkCount,
  });

  final String band;
  final List<ChannelOccupancy> channels;
  final ChannelOccupancy? recommended;
  final double maxScore;
  final int networkCount;

  bool get isEmpty => networkCount == 0;

  static const Map<String, List<int>> _standardChannels = {
    '2.4 GHz': [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14],
    '5 GHz': [
      36,
      40,
      44,
      48,
      52,
      56,
      60,
      64,
      100,
      104,
      108,
      112,
      116,
      120,
      124,
      128,
      132,
      136,
      140,
      144,
      149,
      153,
      157,
      161,
      165,
    ],
    '6 GHz': [
      1,
      5,
      9,
      13,
      17,
      21,
      25,
      29,
      33,
      37,
      41,
      45,
      49,
      53,
      57,
      61,
      65,
      69,
      73,
      77,
      81,
      85,
      89,
      93,
      97,
      101,
      105,
      109,
      113,
      117,
      121,
      125,
      129,
      133,
      137,
      141,
      145,
      149,
      153,
      157,
      161,
      165,
      169,
      173,
      177,
      181,
      185,
      189,
      193,
      197,
      201,
      205,
      209,
      213,
      217,
      221,
      225,
      229,
      233,
    ],
  };

  static ChannelAnalysis analyze(List<WifiNetwork> networks, String band) {
    final bandNetworks = networks
        .where((network) => network.band == band)
        .toList(growable: false);
    final channels = _standardChannels[band] ?? const <int>[];
    final occupancies = <ChannelOccupancy>[];

    for (final channel in channels) {
      final candidateFreq = frequencyForChannel(channel, band);
      var interference = 0.0;
      var overlapCount = 0;
      final primaryNetworks = <WifiNetwork>[];

      for (final network in bandNetworks) {
        final apFreq = network.frequencyMhz;
        if (apFreq <= 0) continue;
        final apWidth = network.channelWidthMhz > 0
            ? network.channelWidthMhz
            : 20;
        const candidateWidth = 20;
        final distance = (candidateFreq - apFreq).abs();
        final overlapWindow = (apWidth + candidateWidth) / 2;
        final overlap = (1 - distance / overlapWindow)
            .clamp(0.0, 1.0)
            .toDouble();
        if (overlap > 0) {
          overlapCount++;
          final weight = ((network.rssi + 100) / 70).clamp(0.05, 1.0);
          interference += weight * overlap;
        }
        if (network.channel == channel) {
          primaryNetworks.add(network);
        }
      }

      final penalty = _penalty(channel, band);
      occupancies.add(
        ChannelOccupancy(
          channel: channel,
          frequencyMhz: candidateFreq,
          interference: interference,
          overlapCount: overlapCount,
          networks: primaryNetworks,
          penalty: penalty,
        ),
      );
    }

    final maxScore = occupancies.isEmpty
        ? 0.0
        : occupancies.map((e) => e.score).reduce((a, b) => a > b ? a : b);
    ChannelOccupancy? recommended;
    if (bandNetworks.isNotEmpty) {
      final sorted = [...occupancies]
        ..sort((a, b) => a.score.compareTo(b.score));
      recommended = sorted.first;
    }

    return ChannelAnalysis(
      band: band,
      channels: occupancies,
      recommended: recommended,
      maxScore: maxScore,
      networkCount: bandNetworks.length,
    );
  }

  static double _penalty(int channel, String band) {
    if (band == '2.4 GHz') {
      if (channel == 14) return 0.2;
      if (channel != 1 && channel != 6 && channel != 11) return 0.08;
      return 0;
    }
    if (band == '5 GHz') {
      if (channel >= 52 && channel <= 144) return 0.06;
      return 0;
    }
    return 0;
  }

  static int frequencyForChannel(int channel, String band) {
    if (band == '2.4 GHz') {
      if (channel == 14) return 2484;
      return 2407 + channel * 5;
    }
    if (band == '5 GHz') return 5000 + channel * 5;
    return 5950 + channel * 5;
  }
}
