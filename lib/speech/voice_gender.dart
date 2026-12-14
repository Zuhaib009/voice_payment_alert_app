/// Requested voice gender for announcements.
enum VoiceGender {
  female,
  male;

  static VoiceGender fromWire(String? value) =>
      value == 'male' ? VoiceGender.male : VoiceGender.female;
}
