$(function()
{
	leaveAvailable();
	$('#leave_type_id').change(function(){
		leaveAvailable();
	});
});

function leaveAvailable(){
    var issueID = $('#leave_type_id').val();
    var userID = $('#user_id').val();
	var url = "/wkleaverequest/get_leave_available_hours?issue_id="+ issueID +"&user_id=" + userID;
      $.ajax({
        url: url,
		type: 'get',
		success: function(data){
			var result = data[0];
            $('#AvailableHours').show();
            var label = ' <b>' + result.label + '</b>' + '<span style="padding-left: 5px;">' + result.hours + '</span>';
            $('#AvailableHours').html(label);
        },
        beforeSend: function(){
            $(this).parent().addClass('ajax-loading');
        },
        complete: function(){
            $(this).parent().removeClass('ajax-loading');
        }
	  });
}
// "Calculate days" of the leave request form: shows the inclusive day count
// between the first and the last day.
document.addEventListener('click', function (event) {
  var btn = event.target.closest ? event.target.closest('#calculate_days') : null;
  if (!btn) { return; }
  var start = document.getElementById('start_date');
  var end = document.getElementById('end_date');
  var out = document.getElementById('calculated_days');
  if (!start || !end || !out) { return; }
  if (!start.value || !end.value) { out.textContent = ''; return; }
  var days = (new Date(end.value) - new Date(start.value)) / 86400000 + 1;
  out.textContent = days > 0 ? String(days) : '';
});
