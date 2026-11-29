import 'package:flutter/material.dart';
import '../constants/app_theme.dart';
import '../constants/colors.dart';
import '../constants/theme_controller.dart';
import '../database/db_helper.dart';
import '../services/sync_service.dart';
import '../services/update_service.dart';
import '../widgets/shad_components.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int totalImoveis = 0;
  bool syncing = false;
  bool checkingUpdate = false;
  double downloadProgress = 0;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final c = await DBHelper.instance.countImoveis();
    if (mounted) setState(() => totalImoveis = c);
  }

  Future<void> _syncGitHub() async {
    setState(() => syncing = true);
    try {
      final res = await SyncService.syncFromGitHub();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sincronizado! +${res['novos']} novos, ${res['atualizados']} atualizados.')),
        );
      }
      await _loadStats();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
    } finally {
      if (mounted) setState(() => syncing = false);
    }
  }

  Future<void> _checkUpdates() async {
    setState(() => checkingUpdate = true);
    final info = await UpdateService.checkUpdate();
    if (!mounted) return;
    setState(() => checkingUpdate = false);

    if (info == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Você já está na versão mais recente (v2.0.0)!')));
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceOf(ctx),
        title: Text('Nova Versão v${info.version} Disponível', style: TextStyle(color: AppColors.textMainOf(ctx), fontWeight: FontWeight.w700)),
        content: Text(info.releaseNotes, style: TextStyle(color: AppColors.textMutedOf(ctx), fontSize: 13)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Depois')),
          ShadButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await UpdateService.downloadAndInstallApk(info.apkUrl, (p) {
                if (mounted) setState(() => downloadProgress = p);
              });
            },
            child: const Text('Baixar e Instalar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes & Sistema')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          ShadCard(
            header: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: AppColors.brand, borderRadius: BorderRadius.circular(10)),
                  child: const Center(child: Text('i', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900))),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Geo Busca Imóveis', style: TextStyle(color: AppColors.textMainOf(context), fontSize: 16, fontWeight: FontWeight.w800)),
                      Text('Versão v2.0.1 (Build 13)', style: AppTheme.mono(fontSize: 11.5, color: AppColors.brand)),
                    ],
                  ),
                ),
                ShadBadge.success(child: Text('$totalImoveis imóveis')),
              ],
            ),
            content: Text(
              'Motor nativo offline/online com 9 drivers específicos (Caixa, BB, Leilão Imóvel, Zuk, Santander, Bradesco, Itaú, Inter, Sicredi, Smart Leilões).',
              style: TextStyle(color: AppColors.textMutedOf(context), fontSize: 12.5, height: 1.4),
            ),
          ),

          const SizedBox(height: 12),
          ShadCard(
            content: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Modo Escuro (Dark Mode)', style: TextStyle(color: AppColors.textMainOf(context), fontWeight: FontWeight.w600)),
                  subtitle: Text('Alterne entre aparência escura e clara institucional', style: TextStyle(color: AppColors.textDimOf(context), fontSize: 12)),
                  value: isDark,
                  activeColor: AppColors.brand,
                  onChanged: (_) => ThemeController.toggle(),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          ShadCard(
            header: Text('Sincronização & Atualizações', style: TextStyle(color: AppColors.textMainOf(context), fontSize: 14, fontWeight: FontWeight.w700)),
            content: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: ShadButton.outline(
                    onPressed: syncing ? null : _syncGitHub,
                    icon: syncing
                        ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.cloud_download_outlined, size: 17),
                    child: Text(syncing ? 'Sincronizando...' : 'Sincronizar Base Seed (GitHub)'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ShadButton(
                    onPressed: checkingUpdate ? null : _checkUpdates,
                    icon: const Icon(Icons.system_update_outlined, size: 17),
                    child: Text(checkingUpdate ? 'Verificando...' : 'Verificar Atualizações do APK'),
                  ),
                ),
                if (downloadProgress > 0 && downloadProgress < 1) ...[
                  const SizedBox(height: 10),
                  LinearProgressIndicator(value: downloadProgress, color: AppColors.brand),
                ],
              ],
            ),
          ),

          const SizedBox(height: 12),
          ShadCard(
            header: Text('Manutenção do Banco Local', style: TextStyle(color: AppColors.textMainOf(context), fontSize: 14, fontWeight: FontWeight.w700)),
            content: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ShadButton.outline(
                        onPressed: () async {
                          await DBHelper.instance.clearCache();
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cache de cidades e estados limpo!')));
                        },
                        child: const Text('Limpar Cache'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ShadButton.outline(
                        onPressed: () async {
                          await DBHelper.instance.resetDatabase();
                          await _loadStats();
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Base padrão (Seed) restaurada!')));
                        },
                        child: const Text('Restaurar Seed'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ShadButton.destructive(
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          backgroundColor: AppColors.surfaceOf(ctx),
                          title: Text('Apagar Tudo?', style: TextStyle(color: AppColors.textMainOf(ctx), fontWeight: FontWeight.w700)),
                          content: Text(
                            'Isso irá apagar TODOS os imóveis, favoritos, alertas, logs e cache do aplicativo, deixando o banco zerado para novas buscas.',
                            style: TextStyle(color: AppColors.textMutedOf(ctx), fontSize: 13),
                          ),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                            ShadButton.destructive(onPressed: () => Navigator.pop(ctx, true), child: const Text('Apagar Tudo')),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        await DBHelper.instance.wipeAllData();
                        await _loadStats();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Base de dados completamente zerada!')),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.delete_forever_outlined, size: 17),
                    child: const Text('Resetar & Apagar Toda Base de Dados'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
