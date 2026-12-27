import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../services/voice_service.dart';
import '../theme/app_theme.dart';

class VoiceSearchField extends StatefulWidget {
  final String label;
  final String hint;
  final String language;
  final List<TransitStop> stops;
  final TransitStop? selectedStop;
  final void Function(TransitStop stop) onSelected;
  final Future<List<TransitStop>> Function(String query)? onSearchLocations;
  final IconData prefixIcon;

  const VoiceSearchField({
    super.key,
    required this.label,
    required this.hint,
    required this.language,
    required this.stops,
    this.selectedStop,
    required this.onSelected,
    this.onSearchLocations,
    this.prefixIcon = Icons.search,
  });

  @override
  State<VoiceSearchField> createState() => _VoiceSearchFieldState();
}

class _VoiceSearchFieldState extends State<VoiceSearchField> {
  final VoiceService _voice = VoiceService();
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _listening = false;

  @override
  void initState() {
    super.initState();
    if (widget.selectedStop != null) {
      _controller.text = widget.selectedStop!.name.inLang(widget.language);
    }
  }

  @override
  void didUpdateWidget(covariant VoiceSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedStop != oldWidget.selectedStop ||
        widget.language != oldWidget.language) {
      final newText = widget.selectedStop?.name.inLang(widget.language) ?? '';
      if (_controller.text != newText) {
        _controller.text = newText;
      }
    }
  }

  @override
  void dispose() {
    _voice.stopListening();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _toggleVoice() async {
    if (_listening) {
      await _voice.stopListening();
      if (mounted) setState(() => _listening = false);
      return;
    }

    setState(() => _listening = true);
    final started = await _voice.startListening(
      langCode: widget.language,
      onResult: (words) {
        if (!mounted) return;
        _controller.text = words;
        _controller.selection =
            TextSelection.fromPosition(TextPosition(offset: words.length));
        _focusNode.requestFocus();

        // Auto-match if spoken text closely matches a stop name
        final q = words.toLowerCase();
        final matches = widget.stops.where((s) {
          return s.name.en.toLowerCase().contains(q) ||
              s.name.hi.toLowerCase().contains(q) ||
              s.name.kn.toLowerCase().contains(q) ||
              s.area.toLowerCase().contains(q);
        }).toList();
        if (matches.length == 1) {
          widget.onSelected(matches.first);
        }
      },
      onDone: () {
        if (mounted) setState(() => _listening = false);
      },
    );

    if (!started && mounted) {
      setState(() => _listening = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppStrings.t(widget.language, 'voiceUnavailable')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<TransitStop>(
      textEditingController: _controller,
      focusNode: _focusNode,
      displayStringForOption: (stop) => stop.name.inLang(widget.language),
      optionsBuilder: (textEditingValue) async {
        final q = textEditingValue.text.trim();
        if (q.isEmpty) return widget.stops;
        if (widget.onSearchLocations != null && q.length >= 2) {
          final remote = await widget.onSearchLocations!(q);
          if (remote.isNotEmpty) return remote;
        }
        final ql = q.toLowerCase();
        return widget.stops.where((s) {
          return s.name.en.toLowerCase().contains(ql) ||
              s.name.hi.toLowerCase().contains(ql) ||
              s.name.kn.toLowerCase().contains(ql) ||
              s.code.toLowerCase().contains(ql) ||
              s.area.toLowerCase().contains(ql);
        });
      },
      onSelected: (stop) {
        widget.onSelected(stop);
        _focusNode.unfocus();
      },
      fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
        return TextField(
          controller: controller,
          focusNode: focusNode,
          onSubmitted: (_) => onSubmitted(),
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: _listening
                ? AppStrings.t(widget.language, 'voiceListening')
                : widget.hint,
            prefixIcon: Icon(widget.prefixIcon, color: AppTheme.primaryBlue),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (controller.text.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.clear, size: 20),
                    onPressed: () {
                      controller.clear();
                      setState(() {});
                    },
                  ),
                IconButton(
                  tooltip: 'Voice search',
                  icon: Icon(
                    _listening ? Icons.mic : Icons.mic_none,
                    color: _listening ? AppTheme.dangerRed : AppTheme.accentTeal,
                  ),
                  onPressed: _toggleVoice,
                ),
              ],
            ),
          ),
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(14),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240, maxWidth: 420),
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 6),
                shrinkWrap: true,
                itemCount: options.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, idx) {
                  final stop = options.elementAt(idx);
                  final isWorld = stop.source == 'world';
                  final isMetro = stop.type == 'metro';
                  final isHub = stop.type == 'interchange';
                  return ListTile(
                    dense: true,
                    leading: Icon(
                      isWorld
                          ? Icons.public
                          : (isHub
                              ? Icons.hub
                              : (isMetro ? Icons.subway : Icons.directions_bus)),
                      color: isWorld
                          ? AppTheme.accentTeal
                          : (isHub
                              ? AppTheme.primaryBlue
                              : (isMetro ? AppTheme.metroPurple : AppTheme.busBlue)),
                    ),
                    title: Text(stop.name.inLang(widget.language)),
                    subtitle: Text(
                      isWorld && stop.displayName.isNotEmpty
                          ? stop.displayName
                          : '${stop.area} • ${stop.code}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: isWorld
                        ? const Chip(
                            label: Text('WORLD', style: TextStyle(fontSize: 10)),
                            visualDensity: VisualDensity.compact,
                          )
                        : (stop.distanceKm != null
                            ? Text('${stop.distanceKm!.toStringAsFixed(1)} km')
                            : null),
                    onTap: () => onSelected(stop),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
