import 'package:flutter/material.dart';
import '../services/android_map_configuration.dart';

class AndroidMapSettingsPage extends StatefulWidget {
  final AndroidMapConfiguration? configuration;
  const AndroidMapSettingsPage({super.key, this.configuration});
  @override
  State<AndroidMapSettingsPage> createState() => _AndroidMapSettingsPageState();
}

class _AndroidMapSettingsPageState extends State<AndroidMapSettingsPage> {
  late final AndroidMapConfiguration configuration =
      widget.configuration ?? AndroidMapConfiguration.instance;
  late final TextEditingController search, routing, vworldKey;
  bool saving = false, walkingConfirmed = true;
  String? error;
  @override
  void initState() {
    super.initState();
    final value = configuration.value;
    final keySource = value.isVWorld ? value : configuration.defaults;
    vworldKey = TextEditingController(
      text: keySource.isVWorld
          ? RegExp(
                  r'/req/wmts/1\.0\.0/([^/]+)/',
                ).firstMatch(keySource.tiles)?.group(1) ??
                ''
          : '',
    );
    search = TextEditingController(text: value.search);
    routing = TextEditingController(text: value.routing);
  }

  Widget keyField() => TextField(
    key: const ValueKey('vworld-key'),
    controller: vworldKey,
    enabled: !saving,
    obscureText: true,
    autocorrect: false,
    enableSuggestions: false,
    decoration: const InputDecoration(
      labelText: '브이월드 인증키',
      hintText: '발급받은 인증키 입력',
    ),
  );

  @override
  void dispose() {
    for (final controller in [search, routing, vworldKey]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (!walkingConfirmed) {
      setState(() => error = '도보 전용 서버인지 확인해 주세요.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final value = configuration.value;
      final defaults = configuration.defaults;
      final next = configuration.preferGarden
          ? AndroidMapEndpoints(
              tiles: value.tiles,
              attribution: value.attribution,
              attributionUrl: value.attributionUrl,
              search: search.text.trim(),
              routing: routing.text.trim(),
            )
          : defaults.usesVWorldProxy && vworldKey.text.trim().isEmpty
          ? AndroidMapEndpoints(
              tiles: defaults.tiles,
              attribution: defaults.attribution,
              attributionUrl: defaults.attributionUrl,
              search: search.text.trim(),
              routing: routing.text.trim(),
            )
          : AndroidMapEndpoints(
              tiles: value.tiles,
              attribution: value.attribution,
              attributionUrl: value.attributionUrl,
              search: search.text.trim(),
              routing: routing.text.trim(),
            ).withVWorld(vworldKey.text);
      await configuration.save(next, illustrated: false);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted)
        setState(
          () => error = e is FormatException ? e.message : '지도 설정을 저장하지 못했어요.',
        );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('지도 서비스 설정'),
        automaticallyImplyLeading: !saving,
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Card(
            child: ListTile(
              leading: Icon(
                configuration.preferGarden
                    ? Icons.park_outlined
                    : Icons.lock_outline,
              ),
              title: Text(
                configuration.preferGarden
                    ? '배경 지도 · 멍케이션 가든 3D'
                    : '배경 지도 · 브이월드',
              ),
              subtitle: Text(
                configuration.preferGarden
                    ? 'OpenFreeMap 기반의 디자인 지도예요. 건물 높이는 보기 쉽게 축약하며 실제 높이를 뜻하지 않아요. 검색·경로 서비스는 별개예요.'
                    : configuration.canDisplayVWorld
                    ? '브이월드로 설정돼 있어요. 검색·도보 경로 서비스는 배경 지도와 별개예요.'
                    : '브이월드 연결 설정이 필요해요. 다른 지도는 표시하지 않아요.',
              ),
            ),
          ),
          if (!configuration.preferGarden) ...[
            if (configuration.defaults.isVWorld)
              const Text('브이월드가 앱 기본 지도로 자동 적용돼요.')
            else ...[
              keyField(),
              const SizedBox(height: 8),
              const Text(
                '브이월드에서 발급받은 키가 필요해요. 웹용 키에는 사용할 사이트 주소를 등록해 주세요. 저장하면 이 기기의 지도에 적용돼요.',
              ),
            ],
          ],
          const SizedBox(height: 20),
          ExpansionTile(
            title: const Text('고급 서비스 설정'),
            children: [
              if (!configuration.preferGarden &&
                  configuration.defaults.isVWorld &&
                  !configuration.defaults.usesVWorldProxy)
                keyField(),
              const Text(
                '검색·경로 주소 변경은 웹·Android에 적용돼요. iPhone의 검색·도보 경로는 Apple 지도를 유지해요. 검색어·위치·목적지는 해당 제공자로 전송되며 사용 한도와 조건을 확인해 주세요.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: search,
                enabled: !saving,
                decoration: const InputDecoration(
                  labelText: 'Nominatim 호환 검색 주소',
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: routing,
                enabled: !saving,
                onChanged: (_) => setState(() => walkingConfirmed = false),
                decoration: const InputDecoration(
                  labelText: 'OSRM 보행자 전용 서버 기본 주소',
                ),
                maxLines: 2,
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: walkingConfirmed,
                onChanged: saving
                    ? null
                    : (v) => setState(() => walkingConfirmed = v ?? false),
                title: const Text('입력한 경로 서버가 보행자 전용임을 확인했어요.'),
                subtitle: const Text('차량 서버에 foot 문자열만 붙여도 도보 경로가 되는 것은 아니에요.'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (error != null)
            Text(error!, style: const TextStyle(color: Colors.brown)),
          FilledButton(
            onPressed: saving ? null : save,
            child: Text(saving ? '저장 중…' : '지도 설정 저장'),
          ),
          TextButton(
            onPressed: saving
                ? null
                : () {
                    final defaults = configuration.defaults;
                    setState(() {
                      vworldKey.text = defaults.isVWorld
                          ? RegExp(
                                  r'/req/wmts/1\.0\.0/([^/]+)/',
                                ).firstMatch(defaults.tiles)?.group(1) ??
                                ''
                          : '';
                      search.text = defaults.search;
                      routing.text = defaults.routing;
                      walkingConfirmed = true;
                    });
                  },
            child: const Text('기본값 불러오기'),
          ),
        ],
      ),
    ),
  );
}
