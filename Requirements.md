Iam looking to develop a mobile application for an office parking slot reservation and administration .

It has the following three set of users 

1. Employee 
2. Admin 
3. Service Helper 


Employee has the following use case 

Registration - One time 


1. Employee registers with his/her Employee Id, Name, Home office, Vehicle Id( Optional)
2. Validate Employee id , Name for basic checks , duplicates 


Check in - Daily 

 1.Employee comes to office 
2. Parks his /her slot 
3. Opens the app, choses the slot and checks in 


Admin has the following use case 

Registration Approval
1. The Admin opens the app 
2. Looks at the registration and approves it 
3. The notification is sent to the Employee as an email 

Slot Management 

1. The Admin can add new slots - the slot has floor , Slot ID . The email goes to all employees
2. The admin can view existing slots 
3. The Admin can choose an existing slot and delete it 
4. After deletion, the email goes to all employees

Selecting Service helper 

1. The  admin can choose the phone number and make him /her service helper


Service Helper 
1. The service helper enters the mobile number, the system sends a OTP and he enters the OTP 
2. The service helper goes daily, checks the slots which are not checked in and has a vehicle 
3. He marks the slot which is not 



Super Admin
1. The Super admin can choose an employe and make him/her admin for a location
