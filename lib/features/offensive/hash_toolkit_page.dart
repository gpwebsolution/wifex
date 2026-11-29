import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/hash_utils.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';

class HashToolkitPage extends StatefulWidget {
  const HashToolkitPage({super.key});

  @override
  State<HashToolkitPage> createState() => _HashToolkitPageState();
}

class _HashToolkitPageState extends State<HashToolkitPage> {
  final _controller = TextEditingController();
  List<HashEntry> _hashes = const [];
  String _identification = 'Informe um hash para identificar.';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _update(String value) {
    setState(() {
      _hashes = value.isEmpty ? const [] : HashUtils.digestAll(value);
      _identification = HashUtils.identify(value);
    });
  }

  void _copy(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$label copiado')));
  }

  @override
  Widget build(BuildContext context) {
    return ToolPageScaffold(
      title: 'Hash Toolkit',
      subtitle: 'MD5, SHA-1, SHA-2 e identificação',
      icon: Icons.tag_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WifexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  title: 'Entrada',
                  subtitle: 'Texto para gerar hashes ou hash para identificar',
                ),
                TextField(
                  controller: _controller,
                  onChanged: _update,
                  minLines: 3,
                  maxLines: 8,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    height: 1.5,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Cole um texto, senha de teste ou hash...',
                    prefixIcon: Padding(
                      padding: EdgeInsets.only(bottom: 52),
                      child: Icon(Icons.notes_rounded, size: 19),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                MetricRow(
                  label: 'Identificação',
                  value: _identification,
                  icon: Icons.fingerprint_rounded,
                  showDivider: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_hashes.isNotEmpty) ...[
            WifexCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(
                    title: 'Hashes do conteúdo',
                    subtitle: 'Calculados localmente, sem enviar dados',
                  ),
                  for (final entry in _hashes)
                    _HashRow(
                      entry: entry,
                      onCopy: () => _copy(entry.algorithm, entry.digest),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          const InfoNote(
            title: 'Uso responsável',
            text:
                'MD5 e SHA-1 são inadequados para senhas e assinaturas. Para '
                'armazenar senhas use Argon2id, scrypt ou bcrypt. O '
                'identificador apenas sugere o algoritmo pelo formato; não '
                'quebra nem reverte o hash.',
            icon: Icons.security_rounded,
          ),
        ],
      ),
    );
  }
}

class _HashRow extends StatelessWidget {
  const _HashRow({required this.entry, required this.onCopy});

  final HashEntry entry;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borderSoft)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 58,
            child: Text(
              entry.algorithm,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppColors.cyan,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SelectableText(
              entry.digest,
              style: const TextStyle(
                fontSize: 10,
                height: 1.45,
                fontFamily: 'monospace',
                color: AppColors.textSecondary,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Copiar',
            onPressed: onCopy,
            icon: const Icon(Icons.copy_rounded, size: 16),
          ),
        ],
      ),
    );
  }
}
