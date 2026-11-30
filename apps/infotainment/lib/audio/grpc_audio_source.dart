import 'dart:async';
import 'dart:io';

import 'package:fixnum/fixnum.dart';
import 'package:flutter/foundation.dart';
import 'package:grpc/grpc.dart';

import '../data/gateway_connection.dart';
import '../gen/f250/audio/v1/audio.pbgrpc.dart' as pb;
import 'audio_state.dart';

AudioSource createGrpcAudioSource(GatewayEndpoint endpoint) => GrpcAudioSource(endpoint: endpoint);

/// services/audio-manager over gRPC (`f250.audio.v1`, ADR-0039). Reconnects
/// on its own. audio-manager sends at least once a second; after
/// [silentAfter] with nothing the link counts as down and nothing is shown
/// as current (no phone, no track, no pairing window).
class GrpcAudioSource implements AudioSource {
  GrpcAudioSource({
    required this.endpoint,
    this.retryDelay = const Duration(seconds: 1),
    this.callTimeout = const Duration(seconds: 5),
    this.silentAfter = const Duration(seconds: 3),
  });

  final GatewayEndpoint endpoint;
  final Duration retryDelay, callTimeout, silentAfter;

  ClientChannel? _channel;
  pb.AudioServiceClient? _client;
  StreamSubscription<pb.WatchAudioResponse>? _stream;
  Timer? _retry, _silence;
  bool _running = false;

  final _status = ValueNotifier(const AudioStatus(link: AudioLink.connecting));

  @override
  ValueListenable<AudioStatus> get status => _status;

  @override
  void start() {
    if (_running) return;
    _running = true;
    final (host, port) = switch (endpoint) {
      UnixEndpoint(:final path) => (InternetAddress(path, type: InternetAddressType.unix), 0),
      TcpEndpoint(:final host, :final port) => (host as Object, port),
    };
    _channel = ClientChannel(host, port: port, options: const ChannelOptions(credentials: ChannelCredentials.insecure()));
    _client = pb.AudioServiceClient(_channel!);
    _status.value = AudioStatus(link: AudioLink.connecting, detail: 'connecting to $endpoint');
    _connect();
  }

  @override
  void stop() {
    _running = false;
    _retry?.cancel();
    _silence?.cancel();
    _stream?.cancel();
    _channel?.shutdown();
    _stream = null;
    _channel = null;
    _client = null;
  }

  pb.AudioServiceClient _need() {
    final c = _client;
    if (c == null) throw StateError('audio-manager not connected');
    return c;
  }

  CallOptions get _opts => CallOptions(timeout: callTimeout);

  void _connect() {
    final client = _client;
    if (!_running || client == null) return;
    _armSilence();
    _stream = client.watchAudio(pb.WatchAudioRequest()).listen(
      (r) {
        _armSilence();
        _status.value = AudioStatus(link: AudioLink.up, report: reportFromPb(r));
      },
      onError: (Object e) => _down(e is GrpcError ? (e.message ?? e.codeName) : '$e'),
      onDone: () => _down('audio-manager ended the stream'),
    );
  }

  void _armSilence() {
    _silence?.cancel();
    _silence = Timer(silentAfter, () => _down('audio-manager stopped answering'));
  }

  void _down(String why) {
    _silence?.cancel();
    _stream?.cancel();
    _stream = null;
    if (!_running) return;
    _status.value = AudioStatus(link: AudioLink.down, detail: why);
    _retry?.cancel();
    _retry = Timer(retryDelay, _connect);
  }

  @override
  Future<CommandResult> control(MediaCommand c) async {
    final r = await _need().control(
      pb.ControlRequest(
        source: 'dashboard',
        command: switch (c) {
          MediaCommand.play => pb.Command.COMMAND_PLAY,
          MediaCommand.pause => pb.Command.COMMAND_PAUSE,
          MediaCommand.next => pb.Command.COMMAND_NEXT,
          MediaCommand.previous => pb.Command.COMMAND_PREVIOUS,
        },
      ),
      options: _opts,
    );
    return CommandResult(ok: r.sent, detail: r.detail);
  }

  @override
  Future<CommandResult> openPairing([int seconds = 0]) async {
    final r = await _need().openPairing(pb.OpenPairingRequest(seconds: seconds, source: 'dashboard'), options: _opts);
    return CommandResult(ok: r.accepted, detail: r.detail);
  }

  @override
  Future<bool> closePairing() async {
    final r = await _need().closePairing(pb.ClosePairingRequest(source: 'dashboard'), options: _opts);
    return r.closing;
  }

  @override
  Future<CommandResult> confirm(int id, bool accept) async {
    final r = await _need().confirmPairing(
      pb.ConfirmPairingRequest(id: Int64(id), accept: accept, source: 'dashboard'),
      options: _opts,
    );
    return CommandResult(ok: r.answered, detail: r.detail);
  }

  @override
  Future<CommandResult> connectPhone(String address) async {
    final r = await _need().connectPhone(pb.ConnectPhoneRequest(address: address, source: 'dashboard'), options: _opts);
    return CommandResult(ok: r.accepted, detail: r.detail);
  }

  @override
  Future<CommandResult> disconnectPhone(String address) async {
    final r = await _need().disconnectPhone(pb.DisconnectPhoneRequest(address: address, source: 'dashboard'), options: _opts);
    return CommandResult(ok: r.accepted, detail: r.detail);
  }

  @override
  Future<CommandResult> forgetPhone(String address) async {
    final r = await _need().forgetPhone(pb.ForgetPhoneRequest(address: address, source: 'dashboard'), options: _opts);
    return CommandResult(ok: r.accepted, detail: r.detail);
  }

  @override
  Future<SpeakerSnapshot> getSpeakers() async {
    final r = await _need().getSpeakerSettings(pb.GetSpeakerSettingsRequest(), options: _opts);
    final l = r.limits;
    return SpeakerSnapshot(
      settings: speakersFromPb(r.settings),
      defaults: speakersFromPb(r.defaults),
      limits: SpeakerLimits(
        steps: l.steps,
        stepDb: l.stepDb,
        subMinDb: l.subMinDb,
        subMaxDb: l.subMaxDb,
        crossoverMinHz: l.crossoverMinHz,
        crossoverMaxHz: l.crossoverMaxHz,
        crossoverStepHz: l.crossoverStepHz,
      ),
    );
  }

  @override
  Future<CommandResult> setSpeakers(SpeakerSettings s) async {
    final r = await _need().setSpeakerSettings(
      pb.SetSpeakerSettingsRequest(
        source: 'dashboard',
        settings: pb.SpeakerSettings(
          fader: s.fader,
          balance: s.balance,
          subLevelDb: s.subLevelDb,
          crossoverHz: s.crossoverHz,
        ),
      ),
      options: _opts,
    );
    return CommandResult(ok: r.applied, detail: r.detail);
  }

  @override
  Future<CoverArtImage?> coverArt(String id) async {
    final r = await _need().getCoverArt(pb.GetCoverArtRequest(id: id), options: _opts);
    if (!r.found || r.image.isEmpty) return null;
    return CoverArtImage(bytes: Uint8List.fromList(r.image), mimeType: r.mimeType);
  }

  @override
  Future<CommandResult> setVolume(VolumeChange c) async {
    final req = pb.SetVolumeRequest(source: 'dashboard');
    final steps = c.steps, level = c.level, mute = c.mute;
    if (steps != null) {
      req.steps = steps;
    } else if (level != null) {
      req.level = level;
    } else if (mute != null) {
      req.mute = switch (mute) {
        MuteAction.mute => pb.MuteChange.MUTE_CHANGE_MUTE,
        MuteAction.unmute => pb.MuteChange.MUTE_CHANGE_UNMUTE,
        MuteAction.toggle => pb.MuteChange.MUTE_CHANGE_TOGGLE,
      };
    }
    final r = await _need().setVolume(req, options: _opts);
    // Not applied (no filter-chain) is said by the volume itself; the detail
    // is only what wasn't as asked.
    return CommandResult(ok: true, detail: r.detail);
  }

  @override
  Future<CommandResult> answerCall(int id) async {
    final r = await _need().answerCall(pb.AnswerCallRequest(id: Int64(id), source: 'dashboard'), options: _opts);
    return CommandResult(ok: r.accepted, detail: r.detail);
  }

  @override
  Future<CommandResult> hangUp(int id) async {
    final r = await _need().hangUp(pb.HangUpRequest(id: Int64(id), source: 'dashboard'), options: _opts);
    return CommandResult(ok: r.accepted, detail: r.detail);
  }

  @override
  Future<CommandResult> setMicMuted(bool muted) async {
    final r = await _need().setMicMuted(pb.SetMicMutedRequest(muted: muted, source: 'dashboard'), options: _opts);
    return CommandResult(ok: r.applied, detail: r.detail);
  }

  @override
  Future<CommandResult> dial(String number) async {
    final r = await _need().dial(pb.DialRequest(number: number, source: 'dashboard'), options: _opts);
    return CommandResult(ok: r.accepted, detail: r.detail);
  }

  /// audio-manager has answered a PrepareVoice; a call in flight.
  bool _voicePrepared = false;
  Future<void>? _preparing;

  @override
  Future<void> prepareVoice() {
    if (_voicePrepared) return Future.value();
    final inFlight = _preparing;
    if (inFlight != null) return inFlight;
    final f = _prepareVoice();
    // Set after the call has started: a failure before its first await has
    // already run the body.
    _preparing = f;
    return f.whenComplete(() {
      if (identical(_preparing, f)) _preparing = null;
    });
  }

  Future<void> _prepareVoice() async {
    try {
      await _need().prepareVoice(pb.PrepareVoiceRequest(source: 'dashboard'), options: _opts);
      _voicePrepared = true;
    } on GrpcError catch (e) {
      // An audio-manager from before PrepareVoice loads the voice at boot.
      if (e.code == StatusCode.unimplemented) {
        _voicePrepared = true;
      } else {
        debugPrint('[audio] PrepareVoice failed: ${e.message ?? e.codeName}');
      }
    } on StateError catch (e) {
      debugPrint('[audio] PrepareVoice: ${e.message}');
    }
  }

  @override
  Future<PhonebookData> phonebook() async =>
      phonebookFromPb(await _need().getPhonebook(pb.GetPhonebookRequest(), options: _opts));

  @override
  Future<CommandResult> refreshPhonebook() async {
    final r = await _need().refreshPhonebook(pb.RefreshPhonebookRequest(source: 'dashboard'), options: _opts);
    return CommandResult(ok: r.accepted, detail: r.detail);
  }
}

PhonebookStatus? phonebookStatusFromPb(pb.WatchAudioResponse r, Phone? phone) {
  if (!r.hasPhonebook()) return null;
  final b = r.phonebook;
  final phase = switch (b.state) {
    pb.PhonebookState.PHONEBOOK_STATE_LOADING => PhonebookPhase.loading,
    pb.PhonebookState.PHONEBOOK_STATE_READY => PhonebookPhase.ready,
    pb.PhonebookState.PHONEBOOK_STATE_FAILED => PhonebookPhase.failed,
    pb.PhonebookState.PHONEBOOK_STATE_OFF => PhonebookPhase.off,
    _ => PhonebookPhase.none,
  };
  // A gone phone's lists are never shown.
  if (phone == null && phase != PhonebookPhase.off) return const PhonebookStatus();
  return PhonebookStatus(
    phase: phase,
    detail: b.detail,
    version: b.version.toInt(),
    contacts: b.contacts,
    recentCalls: b.recentCalls,
  );
}

PhonebookData phonebookFromPb(pb.GetPhonebookResponse r) => PhonebookData(
  version: r.version.toInt(),
  contacts: [
    for (final c in r.contacts) Contact(c.name, [for (final n in c.numbers) ContactNumber(n.number, n.label)]),
  ],
  recent: [
    for (final c in r.recentCalls)
      RecentCall(
        name: c.name,
        number: c.number,
        kind: switch (c.kind) {
          pb.RecentKind.RECENT_KIND_RECEIVED => RecentKind.received,
          pb.RecentKind.RECENT_KIND_DIALED => RecentKind.dialed,
          pb.RecentKind.RECENT_KIND_MISSED => RecentKind.missed,
          _ => RecentKind.unknown,
        },
        // The phone's own local time, without a zone.
        time: c.time.isEmpty ? null : DateTime.tryParse(c.time),
      ),
  ],
);

CallPhase callPhaseFromPb(pb.CallState s) => switch (s) {
  pb.CallState.CALL_STATE_INCOMING => CallPhase.incoming,
  pb.CallState.CALL_STATE_WAITING => CallPhase.waiting,
  pb.CallState.CALL_STATE_DIALING => CallPhase.dialing,
  pb.CallState.CALL_STATE_ALERTING => CallPhase.alerting,
  pb.CallState.CALL_STATE_ACTIVE => CallPhase.active,
  pb.CallState.CALL_STATE_HELD => CallPhase.held,
  _ => CallPhase.unknown,
};

/// A call only while its phone is connected (rule 4: a gone phone's call is
/// never shown).
CallsStatus? callsFromPb(pb.WatchAudioResponse r, Phone? phone) {
  if (!r.hasCalls()) return null;
  final c = r.calls;
  final call = phone != null && c.hasCall() && callPhaseFromPb(c.call.state) != CallPhase.unknown
      ? PhoneCall(
          id: c.call.id.toInt(),
          phase: callPhaseFromPb(c.call.state),
          number: c.call.number,
          name: c.call.name,
          withheld: c.call.withheld,
          active: Duration(seconds: c.call.activeS),
          multiparty: c.call.multiparty,
        )
      : null;
  return CallsStatus(
    available: c.available,
    detail: c.detail,
    call: call,
    otherCalls: call == null ? 0 : c.otherCalls,
    micMuted: call != null && c.micMuted,
    phoneName: c.phoneName,
  );
}

SpeakerSettings speakersFromPb(pb.SpeakerSettings s) => SpeakerSettings(
  fader: s.fader,
  balance: s.balance,
  subLevelDb: s.subLevelDb,
  crossoverHz: s.crossoverHz,
);

Phone phoneFromPb(pb.Phone p) => Phone(
  address: p.address,
  name: p.name.isEmpty ? p.address : p.name,
  connected: p.connected,
  paired: p.paired,
  last: p.last,
);

PlayState playStateFromPb(pb.PlayState s) => switch (s) {
  pb.PlayState.PLAY_STATE_STOPPED => PlayState.stopped,
  pb.PlayState.PLAY_STATE_PLAYING => PlayState.playing,
  pb.PlayState.PLAY_STATE_PAUSED => PlayState.paused,
  pb.PlayState.PLAY_STATE_FORWARD_SEEK => PlayState.forwardSeek,
  pb.PlayState.PLAY_STATE_REVERSE_SEEK => PlayState.reverseSeek,
  pb.PlayState.PLAY_STATE_ERROR => PlayState.error,
  _ => PlayState.unknown,
};

AudioReport reportFromPb(pb.WatchAudioResponse r) {
  final ready = r.bluetooth == pb.BluetoothState.BLUETOOTH_STATE_READY;
  // A phone or track while Bluetooth isn't ready would be stale: dropped.
  final phone = ready && r.hasPhone() && r.phone.connected ? phoneFromPb(r.phone) : null;
  final np = r.nowPlaying;
  final p = r.pairing;
  return AudioReport(
    simulated: r.simulated,
    bluetoothReady: ready,
    bluetoothDetail: r.bluetoothDetail,
    phone: phone,
    known: ready ? [for (final k in r.known) phoneFromPb(k)] : const [],
    nowPlaying: phone != null && r.hasNowPlaying()
        ? NowPlaying(
            title: np.title,
            artist: np.artist,
            album: np.album,
            playerName: np.playerName,
            state: playStateFromPb(np.state),
            duration: np.durationMs == 0 ? null : Duration(milliseconds: np.durationMs),
            position: np.hasPosition ? Duration(milliseconds: np.positionMs) : null,
            coverArtId: np.coverArtId,
            coverArtDetail: np.coverArtDetail,
          )
        : null,
    streaming: phone != null && r.streaming,
    pairing: !r.hasPairing()
        ? const PairingStatus()
        : PairingStatus(
            phase: switch (p.state) {
              pb.PairingState.PAIRING_STATE_OPENING => PairingPhase.opening,
              pb.PairingState.PAIRING_STATE_OPEN => PairingPhase.open,
              pb.PairingState.PAIRING_STATE_CLOSING => PairingPhase.closing,
              pb.PairingState.PAIRING_STATE_FAILED => PairingPhase.failed,
              _ => PairingPhase.closed,
            },
            secondsLeft: p.secondsLeft,
            detail: p.detail,
            name: p.name,
            question: p.hasQuestion()
                ? PasskeyQuestion(
                    id: p.question.id.toInt(),
                    phoneName: p.question.phoneName,
                    address: p.question.address,
                    passkey: p.question.showsPasskey ? p.question.passkey : null,
                    secondsLeft: p.question.secondsLeft,
                  )
                : null,
          ),
    dsp: switch (r.dsp) {
      pb.DspState.DSP_STATE_APPLIED => DspPhase.applied,
      pb.DspState.DSP_STATE_STARTING => DspPhase.starting,
      _ => DspPhase.notRunning,
    },
    dspDetail: r.dspDetail,
    speaking: r.prompts.speaking,
    pausedForPrompt: phone != null && r.prompts.musicPaused,
    // An attempt only means something while Bluetooth is up.
    connect: ready && r.hasConnect()
        ? ConnectStatus(
            address: r.connect.address,
            name: r.connect.name.isEmpty ? r.connect.address : r.connect.name,
            automatic: r.connect.automatic,
            detail: r.connect.detail,
          )
        : const ConnectStatus(),
    volume: r.hasVolume() && r.volume.steps > 0
        ? VolumeStatus(
            level: r.volume.level,
            max: r.volume.max,
            steps: r.volume.steps,
            muted: r.volume.muted,
            applied: r.volume.applied,
            detail: r.volume.detail,
          )
        : null,
    calls: callsFromPb(r, phone),
    phonebook: phonebookStatusFromPb(r, phone),
    routingProblem: r.routingProblem,
  );
}
