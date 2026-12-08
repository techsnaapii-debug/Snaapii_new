import 'package:flutter/material.dart';

class SubmitFinalLinkDialog extends StatelessWidget {
  const SubmitFinalLinkDialog({super.key, required this.onSubmit});

  final ValueChanged<List<String>> onSubmit;

  @override
  Widget build(BuildContext context) => Dialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    backgroundColor: const Color(0xFFF0EBFF),
    insetPadding: const EdgeInsets.all(24),
    child: SingleChildScrollView(
      child: SubmitFinalLinkForm(
        onCancel: () => Navigator.of(context).pop(),
        onSubmit: (links) {
          onSubmit(links);
          Navigator.of(context).pop();
        },
      ),
    ),
  );
}

class SubmitFinalLinkForm extends StatefulWidget {
  const SubmitFinalLinkForm({
    super.key,
    required this.onSubmit,
    required this.onCancel,
    this.busy = false,
  });

  final ValueChanged<List<String>> onSubmit;
  final VoidCallback onCancel;
  final bool busy;

  @override
  State<SubmitFinalLinkForm> createState() => _SubmitFinalLinkFormState();
}

class _SubmitFinalLinkFormState extends State<SubmitFinalLinkForm>
    with AutomaticKeepAliveClientMixin<SubmitFinalLinkForm> {
  @override
  bool get wantKeepAlive => true;

  final List<TextEditingController> _linkControllers = [
    TextEditingController(),
  ];

  @override
  void dispose() {
    for (var controller in _linkControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: const Color(0xFFF0E5FB),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Text(
            'Submit Final Link',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1E1A34),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Enter the final content links to finish your campaign.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: Color(0xFF4B5563),
            ),
          ),
          const SizedBox(height: 20),

          for (int i = 0; i < _linkControllers.length; i++) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE5E7EB), width: 1.0),
              ),
              child: TextField(
                controller: _linkControllers[i],
                keyboardType: TextInputType.url,
                enabled: !widget.busy,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  color: Color(0xFF1E1A34),
                ),
                decoration: const InputDecoration(
                  hintText: 'Enter URL Link',
                  hintStyle: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    color: Color(0xFF9CA3AF),
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          GestureDetector(
            onTap: widget.busy
                ? null
                : () {
                    setState(() {
                      _linkControllers.add(TextEditingController());
                    });
                  },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFFE2D6FF),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFB18CFF), width: 1.2),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add, size: 20, color: Color(0xFF1E1A34)),
                  SizedBox(width: 6),
                  Text(
                    'Add another link',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1E1A34),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: widget.busy ? null : widget.onCancel,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: const Color(0xFFD1D5DB),
                      width: 1.2,
                    ),
                  ),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1E1A34),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              GestureDetector(
                onTap: widget.busy
                    ? null
                    : () {
                        final List<String> validLinks = _linkControllers
                            .map((c) => c.text.trim())
                            .where((t) => t.isNotEmpty)
                            .toList();
                        if (validLinks.isNotEmpty) {
                          widget.onSubmit(validLinks);
                        }
                      },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFA78BFA),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Text(
                    widget.busy ? 'Submitting' : 'Submit',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
