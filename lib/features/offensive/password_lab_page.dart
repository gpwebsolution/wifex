import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/password_analyzer.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/stat_tile.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';

class PasswordLabPage extends StatefulWidget {
  const PasswordLabPage({super.key});

  @override
  State<PasswordLabPage> createState() => _PasswordLabPageState();
}

class _PasswordLabPageState extends State<PasswordLabPage> {
  final _controller = TextEditingController();
  bool _obscure = true;
  PasswordAnalysis _analysis = PasswordAnalyzer.analyze('');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _update(String value) {
    setState(() {
      _analysis = PasswordAnalyzer.analyze(value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final analysis = _analysis;
    final color = _strengthColor(analysis.strength);
    return ToolPageScaffold(
      title: 'Password Lab',
      subtitle: 'Entropia e resistência',
      icon: Icons.password_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WifexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  title: 'Senha de teste',
                  subtitle: 'Análise local; nada é enviado ou armazenado',
                ),
                TextField(
                  controller: _controller,
                  onChanged: _update,
                  obscureText: _obscure,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 15,
                    letterSpacing: 1.2,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Digite uma senha para analisar',
                    prefixIcon: const Icon(
                      Icons.lock_outline_rounded,
                      size: 19,
                    ),
                    suffixIcon: IconButton(
                      tooltip: _obscure ? 'Mostrar' : 'Ocultar',
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 19,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          WifexCard(
            gradient: AppColors.heroGradient,
            borderColor: color.withValues(alpha: 0.35),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(color: color.withValues(alpha: 0.5)),
                  ),
                  child: Icon(Icons.shield_outlined, color: color, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        analysis.strength,
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: color,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${analysis.entropyBits.toStringAsFixed(1)} bits de entropia · '
                        '${analysis.crackTime}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusPill(
                  label: '${analysis.length} chars',
                  color: color,
                  showDot: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Entropia',
                  value: analysis.entropyBits.toStringAsFixed(1),
                  unit: 'bits',
                  icon: Icons.bolt_outlined,
                  accent: color,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatTile(
                  label: 'Tempo estimado',
                  value: analysis.crackTime,
                  icon: Icons.timer_outlined,
                  accent: AppColors.info,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          WifexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  title: 'Composição',
                  subtitle: 'Classes de caracteres presentes',
                ),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    AppChip(
                      label: 'minúsculas',
                      icon: Icons.text_fields_rounded,
                      selected: analysis.hasLower,
                    ),
                    AppChip(
                      label: 'MAIÚSCULAS',
                      icon: Icons.text_fields_rounded,
                      selected: analysis.hasUpper,
                    ),
                    AppChip(
                      label: 'números',
                      icon: Icons.numbers_rounded,
                      selected: analysis.hasDigit,
                    ),
                    AppChip(
                      label: 'símbolos',
                      icon: Icons.tag_rounded,
                      selected: analysis.hasSymbol,
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (analysis.warnings.isNotEmpty) ...[
            const SizedBox(height: 12),
            WifexCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(
                    title: 'Achados',
                    subtitle: 'Padrões que reduzem a resistência',
                  ),
                  for (final warning in analysis.warnings)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.warning_amber_rounded,
                            size: 15,
                            color: AppColors.warning,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              warning,
                              style: const TextStyle(
                                fontSize: 11,
                                height: 1.45,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          const InfoNote(
            title: 'Estimativa, não garantia',
            text:
                'O tempo de quebra assume 10 bilhões de tentativas por '
                'segundo e não considera vazamentos, ataques direcionados ou '
                'regras de bloqueio. Para produção, use Argon2id ou scrypt com '
                'salt único e fator de custo adequado.',
            icon: Icons.info_outline_rounded,
          ),
        ],
      ),
    );
  }

  Color _strengthColor(String strength) {
    switch (strength) {
      case 'Muito forte':
      case 'Forte':
        return AppColors.success;
      case 'Média':
        return AppColors.warning;
      case 'Fraca':
        return const Color(0xFFFF7043);
      default:
        return AppColors.danger;
    }
  }
}
