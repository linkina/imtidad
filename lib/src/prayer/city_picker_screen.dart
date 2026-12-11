import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import 'city.dart';
import 'prayer_settings.dart';

/// Position GPS (une fois), nommée d'après la ville la plus proche.
/// Renvoie null si la permission est refusée ou le GPS indisponible.
Future<City?> locateCity() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      return null;
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 20),
      ),
    );
    final db = await CityDatabase.load();
    final near = db.nearest(pos.latitude, pos.longitude);
    if (near == null) return null;
    return City(
      name: near.name,
      nameAr: near.nameAr,
      country: near.country,
      latitude: pos.latitude,
      longitude: pos.longitude,
      timezone: near.timezone,
    );
  } catch (_) {
    return null;
  }
}

/// Bouton « Me localiser » qui enregistre la ville trouvée.
class LocateButton extends StatefulWidget {
  const LocateButton({super.key, this.onDone});

  final VoidCallback? onDone;

  @override
  State<LocateButton> createState() => _LocateButtonState();
}

class _LocateButtonState extends State<LocateButton> {
  bool _busy = false;

  Future<void> _locate() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    final city = await locateCity();
    if (!mounted) return;
    setState(() => _busy = false);
    if (city == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.locationFailed)));
      return;
    }
    await prayerSettings.setCity(city);
    widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FilledButton.icon(
      onPressed: _busy ? null : _locate,
      icon: _busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.my_location),
      label: Text(l10n.locateMe),
    );
  }
}

/// Recherche dans la liste des villes intégrée.
class CitySearch extends StatefulWidget {
  const CitySearch({super.key, this.onChosen, this.shrinkWrap = false});

  final VoidCallback? onChosen;
  final bool shrinkWrap;

  @override
  State<CitySearch> createState() => _CitySearchState();
}

class _CitySearchState extends State<CitySearch> {
  final _db = CityDatabase.load();
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return FutureBuilder(
      future: _db,
      builder: (context, snapshot) {
        final db = snapshot.data;
        final results = db?.search(_query, limit: 30) ?? const <City>[];
        final current = prayerSettings.city;
        return Column(
          mainAxisSize: widget.shrinkWrap ? MainAxisSize.min : MainAxisSize.max,
          children: [
            TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: l10n.searchCity,
              ),
              onChanged: (q) => setState(() => _query = q),
            ),
            const SizedBox(height: 8),
            if (db == null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(l10n.loading),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: widget.shrinkWrap,
                  itemCount: results.length,
                  itemBuilder: (context, i) {
                    final c = results[i];
                    final selected =
                        current != null &&
                        current.name == c.name &&
                        current.country == c.country;
                    return ListTile(
                      dense: true,
                      leading: Icon(
                        selected ? Icons.check_circle : Icons.location_city,
                      ),
                      title: Text(c.label(lang)),
                      subtitle: Text(
                        lang == 'ar' || c.nameAr.isEmpty
                            ? c.country
                            : '${c.nameAr} · ${c.country}',
                      ),
                      onTap: () async {
                        await prayerSettings.setCity(c);
                        widget.onChosen?.call();
                        if (mounted) setState(() {});
                      },
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class CityPickerScreen extends StatelessWidget {
  const CityPickerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void done() => Navigator.of(context).pop();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.chooseCity)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            SizedBox(
              width: double.infinity,
              child: LocateButton(onDone: done),
            ),
            const SizedBox(height: 16),
            Expanded(child: CitySearch(onChosen: done)),
          ],
        ),
      ),
    );
  }
}
