enum CloudStorageProviderType {
  googleDrive('google_drive', 'Google Drive'),
  dropbox('dropbox', 'Dropbox'),
  oneDrive('one_drive', 'Microsoft OneDrive'),
  mega('mega', 'MEGA');

  const CloudStorageProviderType(this.id, this.displayName);

  final String id;
  final String displayName;
}
