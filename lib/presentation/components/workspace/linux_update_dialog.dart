import 'package:flutter/material.dart';
import '../../../domain/services/linux_app_updater.dart';

String linuxUpdateText(BuildContext context, String key) {
  final locale = Localizations.localeOf(context).languageCode;
  return (_copy[locale] ?? _copy['en']!)[key] ?? _copy['en']![key] ?? key;
}

const _copy = {
  'en': {
    'noMacRelease': 'No macOS package is available.',
    'manualMacInstall':
        'Download the update, then quit this app and replace it with the downloaded copy.',
    'downloadMac': 'Download macOS update',
    'downloadFailed': 'Could not open the download.',
    'title': 'Update application',
    'running': 'Running version',
    'available': 'Available version',
    'current': 'This application is up to date.',
    'ready': 'An update is available.',
    'restartNeeded':
        'Another process updated this installation. Restart to use it.',
    'install': 'Install and restart',
    'restart': 'Restart application',
    'retry': 'Check again',
    'close': 'Close',
    'checking': 'Checking for updates…',
    'locking': 'Preparing update…',
    'downloading': 'Downloading',
    'verifying': 'Verifying checksum…',
    'extracting': 'Extracting verified files…',
    'installing': 'Installing…',
    'restarting': 'Starting updated application…',
    'error':
        'The update could not be completed. Your existing installation is kept.',
    'network':
        'Could not reach the release service. Check your connection and retry.',
    'metadata': 'The release metadata is invalid. Check again later.',
    'version':
        'The application build could not be verified. Reinstall using the official installer.',
    'path':
        'Update this application from its ordinary user installation. Use the official installer first.',
    'busy':
        'Another installer or update is running. Wait for it to finish and retry.',
    'downgrade': 'A newer build is already installed. Check again or restart.',
    'checksum': 'The downloaded checksum does not match. Retry the download.',
    'size': 'The download size does not match. Retry the download.',
    'timeout': 'The update timed out. Check your connection and retry.',
    'restartError':
        'The updated application did not start. The previous installation was restored.',
    'notice':
        'Your sign-in is retained. Keep this window open during installation.',
  },
  'pt': {
    'noMacRelease': 'Nenhum pacote para macOS está disponível.',
    'manualMacInstall':
        'Baixe a atualização, feche o aplicativo e substitua-o pela cópia baixada.',
    'downloadMac': 'Baixar atualização para macOS',
    'downloadFailed': 'Não foi possível abrir o download.',
    'title': 'Atualizar aplicativo',
    'running': 'Versão em execução',
    'available': 'Versão disponível',
    'current': 'O aplicativo está atualizado.',
    'ready': 'Uma atualização está disponível.',
    'restartNeeded':
        'Outro processo atualizou esta instalação. Reinicie para usá-la.',
    'install': 'Instalar e reiniciar',
    'restart': 'Reiniciar aplicativo',
    'retry': 'Verificar novamente',
    'close': 'Fechar',
    'checking': 'Verificando atualizações…',
    'locking': 'Preparando atualização…',
    'downloading': 'Baixando',
    'verifying': 'Verificando integridade…',
    'extracting': 'Extraindo arquivos verificados…',
    'installing': 'Instalando…',
    'restarting': 'Iniciando aplicativo atualizado…',
    'error':
        'Não foi possível concluir a atualização. Sua instalação existente foi preservada.',
    'network':
        'Não foi possível acessar o serviço. Verifique a conexão e tente novamente.',
    'metadata':
        'Os dados da versão são inválidos. Verifique novamente mais tarde.',
    'version':
        'Não foi possível verificar a versão do aplicativo. Reinstale pelo instalador oficial.',
    'path':
        'Atualize a instalação do seu usuário. Use primeiro o instalador oficial.',
    'busy':
        'Outro instalador ou atualização está em execução. Aguarde e tente novamente.',
    'downgrade':
        'Uma versão mais recente já está instalada. Verifique novamente ou reinicie.',
    'checksum': 'A integridade do arquivo não confere. Tente baixar novamente.',
    'size': 'O tamanho do arquivo não confere. Tente baixar novamente.',
    'timeout':
        'A atualização excedeu o tempo limite. Verifique a conexão e tente novamente.',
    'restartError':
        'O aplicativo atualizado não iniciou. A instalação anterior foi restaurada.',
    'notice':
        'Seu acesso será mantido. Mantenha esta janela aberta durante a instalação.',
  },
  'th': {
    'noMacRelease': 'ไม่มีแพ็กเกจสำหรับ macOS',
    'manualMacInstall':
        'ดาวน์โหลดอัปเดต จากนั้นปิดแอปนี้และแทนที่ด้วยแอปที่ดาวน์โหลด',
    'downloadMac': 'ดาวน์โหลดอัปเดตสำหรับ macOS',
    'downloadFailed': 'ไม่สามารถเปิดการดาวน์โหลดได้',
    'title': 'อัปเดตแอปพลิเคชัน',
    'running': 'เวอร์ชันที่กำลังทำงาน',
    'available': 'เวอร์ชันที่พร้อมใช้',
    'current': 'แอปพลิเคชันเป็นเวอร์ชันล่าสุดแล้ว',
    'ready': 'มีเวอร์ชันใหม่พร้อมอัปเดต',
    'restartNeeded': 'กระบวนการอื่นอัปเดตแอปนี้แล้ว โปรดเริ่มใหม่เพื่อใช้งาน',
    'install': 'ติดตั้งและเริ่มใหม่',
    'restart': 'เริ่มแอปพลิเคชันใหม่',
    'retry': 'ตรวจสอบอีกครั้ง',
    'close': 'ปิด',
    'checking': 'กำลังตรวจสอบการอัปเดต…',
    'locking': 'กำลังเตรียมการอัปเดต…',
    'downloading': 'กำลังดาวน์โหลด',
    'verifying': 'กำลังตรวจสอบความถูกต้อง…',
    'extracting': 'กำลังแยกไฟล์ที่ตรวจสอบแล้ว…',
    'installing': 'กำลังติดตั้ง…',
    'restarting': 'กำลังเริ่มแอปที่อัปเดต…',
    'error': 'ไม่สามารถอัปเดตได้ การติดตั้งเดิมของคุณยังคงอยู่',
    'network':
        'เชื่อมต่อบริการอัปเดตไม่ได้ โปรดตรวจสอบการเชื่อมต่อแล้วลองอีกครั้ง',
    'metadata': 'ข้อมูลเวอร์ชันไม่ถูกต้อง โปรดตรวจสอบอีกครั้งภายหลัง',
    'version':
        'ตรวจสอบเวอร์ชันแอปไม่ได้ โปรดติดตั้งใหม่ด้วยตัวติดตั้งอย่างเป็นทางการ',
    'path':
        'โปรดอัปเดตจากการติดตั้งของผู้ใช้ โดยใช้ตัวติดตั้งอย่างเป็นทางการก่อน',
    'busy': 'มีตัวติดตั้งหรือการอัปเดตอื่นทำงานอยู่ โปรดรอแล้วลองอีกครั้ง',
    'downgrade':
        'มีเวอร์ชันใหม่กว่าติดตั้งอยู่แล้ว โปรดตรวจสอบอีกครั้งหรือเริ่มใหม่',
    'checksum': 'ความถูกต้องของไฟล์ไม่ตรงกัน โปรดลองดาวน์โหลดอีกครั้ง',
    'size': 'ขนาดไฟล์ไม่ตรงกัน โปรดลองดาวน์โหลดอีกครั้ง',
    'timeout': 'การอัปเดตหมดเวลา โปรดตรวจสอบการเชื่อมต่อแล้วลองอีกครั้ง',
    'restartError': 'แอปที่อัปเดตเริ่มทำงานไม่ได้ ระบบคืนค่าการติดตั้งเดิมแล้ว',
    'notice':
        'ระบบจะเก็บสถานะการเข้าสู่ระบบไว้ โปรดเปิดหน้าต่างนี้ระหว่างการติดตั้ง',
  },
};

Future<void> showLinuxUpdateDialog(BuildContext context) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => LinuxUpdateDialog(updater: LinuxAppUpdater.instance),
);

class LinuxUpdateDialog extends StatefulWidget {
  const LinuxUpdateDialog({super.key, required this.updater});
  final LinuxAppUpdater updater;
  @override
  State<LinuxUpdateDialog> createState() => _LinuxUpdateDialogState();
}

class _LinuxUpdateDialogState extends State<LinuxUpdateDialog> {
  @override
  void initState() {
    super.initState();
    if (!widget.updater.busy) widget.updater.check();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.updater,
    builder: (context, _) {
      final updater = widget.updater;
      String text(String key) => linuxUpdateText(context, key);
      final progress = updater.progress;
      final installing = updater.busy && progress?.phase != 'checking';
      final error = updater.error;
      final errorKey = error?.code == 'restart' ? 'restartError' : error?.code;
      return PopScope(
        canPop: !installing,
        child: AlertDialog(
          title: Text(text('title')),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${text('running')}: ${updater.running?.label ?? '—'}'),
                  if (updater.release != null)
                    Text(
                      '${text('available')}: ${updater.release!.build.label}',
                    ),
                  const SizedBox(height: 16),
                  if (progress != null) ...[
                    Semantics(
                      liveRegion: true,
                      child: Text(text(progress.phase)),
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: progress.fraction),
                    if (progress.phase == 'downloading')
                      Text(
                        '${progress.received} / ${progress.total} bytes',
                        key: const ValueKey('update-bytes'),
                      ),
                  ] else if (error != null) ...[
                    Text(
                      text(
                        errorKey != null && (_copy['en']!.containsKey(errorKey))
                            ? errorKey
                            : 'error',
                      ),
                      key: const ValueKey('update-error'),
                    ),
                    if (error.detail != null) Text(error.detail!),
                  ] else if (updater.checked)
                    Text(
                      text(
                        updater.restartRequired
                            ? 'restartNeeded'
                            : updater.available
                            ? 'ready'
                            : 'current',
                      ),
                    ),
                  if (updater.available ||
                      updater.restartRequired ||
                      installing) ...[
                    const SizedBox(height: 12),
                    Text(text('notice')),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: installing ? null : () => Navigator.pop(context),
              child: Text(text('close')),
            ),
            if (!updater.busy)
              TextButton(onPressed: updater.check, child: Text(text('retry'))),
            if (!updater.busy &&
                error == null &&
                (updater.available || updater.restartRequired))
              FilledButton(
                onPressed: updater.install,
                child: Text(
                  text(updater.restartRequired ? 'restart' : 'install'),
                ),
              ),
          ],
        ),
      );
    },
  );
}
